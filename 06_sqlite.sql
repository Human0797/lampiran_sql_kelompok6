-- 06_sqlite.sql
-- Jalankan dengan: sqlite3 konsumsi_listrik.db < 06_sqlite.sql
-- Jalankan dalam 1 folder bersama file dataset .txt
-- Aktifkan WAL dan foreign key pada setiap koneksi aplikasi.

PRAGMA journal_mode = WAL;
PRAGMA synchronous = FULL;
PRAGMA foreign_keys = ON;
PRAGMA busy_timeout = 5000;

-- Tabel node.
CREATE TABLE IF NOT EXISTS node (
    id_node INTEGER PRIMARY KEY CHECK (id_node BETWEEN 1 AND 50),
    nama_node TEXT NOT NULL UNIQUE,
    lokasi TEXT
);

-- Tabel pembacaan. Satu baris = satu pembacaan dari satu node.
CREATE TABLE IF NOT EXISTS data_pembacaan (
    id_pembacaan INTEGER PRIMARY KEY AUTOINCREMENT,
    id_node INTEGER NOT NULL,
    waktu_pembacaan TEXT NOT NULL,
    daya_aktif_global REAL,
    daya_reaktif_global REAL,
    tegangan REAL,
    arus_global REAL,
    sub_metering_1 REAL,
    sub_metering_2 REAL,
    sub_metering_3 REAL,
    waktu_dibuat TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_node_waktu UNIQUE (id_node, waktu_pembacaan),
    FOREIGN KEY (id_node) REFERENCES node(id_node)
);

-- Bentuk kanal terpisah mengikuti rancangan MariaDB.
CREATE TABLE IF NOT EXISTS data_kanal (
    id_pembacaan INTEGER NOT NULL,
    kode_kanal TEXT NOT NULL CHECK (kode_kanal IN ('SM1','SM2','SM3')),
    energi_wh REAL,
    PRIMARY KEY (id_pembacaan, kode_kanal),
    FOREIGN KEY (id_pembacaan)
        REFERENCES data_pembacaan(id_pembacaan) ON DELETE CASCADE
);

-- Ringkasan per jam, node, dan kanal.
CREATE TABLE IF NOT EXISTS profil_kanal_per_jam (
    jam_profil TEXT NOT NULL,
    id_node INTEGER NOT NULL,
    kode_kanal TEXT NOT NULL CHECK (kode_kanal IN ('SM1','SM2','SM3')),
    total_energi_wh REAL NOT NULL DEFAULT 0,
    jumlah_sampel INTEGER NOT NULL DEFAULT 0,
    PRIMARY KEY (jam_profil, id_node, kode_kanal),
    FOREIGN KEY (id_node) REFERENCES node(id_node)
);

-- Indeks pembanding: buat setelah pengujian BEFORE INDEX.
-- Untuk mulai dari kondisi tanpa indeks tambahan, tabel hanya memiliki UNIQUE
-- uq_node_waktu dan primary key yang dibutuhkan constraint.

-- Isi 50 node secara idempoten.
BEGIN;
WITH RECURSIVE angka(n) AS (
    SELECT 1
    UNION ALL
    SELECT n + 1 FROM angka WHERE n < 50
)
INSERT OR IGNORE INTO node (id_node, nama_node, lokasi)
SELECT n, printf('Node-%02d', n), printf('Lokasi-%02d', n)
FROM angka;
COMMIT;

-- File asli dipisahkan titik koma dan memiliki header.
-- Gunakan sqlite3 CLI:
  .mode csv
  .separator ";"
  .import --skip 1 household_power_consumption.txt staging_uci

-- ============================================================
-- UJI QUERY SEBELUM INDEKS TAMBAHAN
-- ============================================================
EXPLAIN QUERY PLAN
SELECT waktu_pembacaan, id_node,
       daya_aktif_global, tegangan, arus_global
FROM data_pembacaan
WHERE waktu_pembacaan >= '2007-01-01 00:00:00'
  AND waktu_pembacaan <  '2007-01-08 00:00:00'
ORDER BY waktu_pembacaan, id_node;

EXPLAIN QUERY PLAN
SELECT strftime('%Y-%m-%d %H:00:00', p.waktu_pembacaan) AS jam,
       p.id_node, k.kode_kanal,
       SUM(COALESCE(k.energi_wh, 0)) AS total_energi_wh,
       COUNT(k.energi_wh) AS jumlah_sampel
FROM data_pembacaan AS p
JOIN data_kanal AS k ON k.id_pembacaan = p.id_pembacaan
WHERE p.waktu_pembacaan >= '2007-01-01 00:00:00'
  AND p.waktu_pembacaan <  '2007-01-08 00:00:00'
GROUP BY strftime('%Y-%m-%d %H:00:00', p.waktu_pembacaan),
         p.id_node, k.kode_kanal
ORDER BY jam, p.id_node, k.kode_kanal;

EXPLAIN QUERY PLAN
SELECT id_pembacaan, id_node, waktu_pembacaan,
       daya_aktif_global, tegangan
FROM data_pembacaan
WHERE daya_aktif_global > 5.0
   OR tegangan < 200.0
   OR tegangan > 250.0
ORDER BY waktu_pembacaan;

-- ============================================================
-- BUAT INDEKS TAMBAHAN, LALU JALANKAN ULANG EXPLAIN QUERY PLAN
-- ============================================================
CREATE INDEX IF NOT EXISTS idx_sqlite_waktu
    ON data_pembacaan(waktu_pembacaan);
CREATE INDEX IF NOT EXISTS idx_sqlite_daya_aktif
    ON data_pembacaan(daya_aktif_global);
CREATE INDEX IF NOT EXISTS idx_sqlite_tegangan
    ON data_pembacaan(tegangan);
CREATE INDEX IF NOT EXISTS idx_sqlite_kanal_pembacaan
    ON data_kanal(id_pembacaan, kode_kanal);

EXPLAIN QUERY PLAN
SELECT waktu_pembacaan, id_node,
       daya_aktif_global, tegangan, arus_global
FROM data_pembacaan
WHERE waktu_pembacaan >= '2007-01-01 00:00:00'
  AND waktu_pembacaan <  '2007-01-08 00:00:00'
ORDER BY waktu_pembacaan, id_node;

EXPLAIN QUERY PLAN
SELECT strftime('%Y-%m-%d %H:00:00', p.waktu_pembacaan) AS jam,
       p.id_node, k.kode_kanal,
       SUM(COALESCE(k.energi_wh, 0)) AS total_energi_wh,
       COUNT(k.energi_wh) AS jumlah_sampel
FROM data_pembacaan AS p
JOIN data_kanal AS k ON k.id_pembacaan = p.id_pembacaan
WHERE p.waktu_pembacaan >= '2007-01-01 00:00:00'
  AND p.waktu_pembacaan <  '2007-01-08 00:00:00'
GROUP BY strftime('%Y-%m-%d %H:00:00', p.waktu_pembacaan),
         p.id_node, k.kode_kanal
ORDER BY jam, p.id_node, k.kode_kanal;

EXPLAIN QUERY PLAN
SELECT id_pembacaan, id_node, waktu_pembacaan,
       daya_aktif_global, tegangan
FROM data_pembacaan
WHERE daya_aktif_global > 5.0
   OR tegangan < 200.0
   OR tegangan > 250.0
ORDER BY waktu_pembacaan;

-- ============================================================
-- UJI RINGKASAN PER JAM (padanan stored procedure MariaDB)
-- ============================================================
BEGIN;
DELETE FROM profil_kanal_per_jam;
INSERT INTO profil_kanal_per_jam
    (jam_profil, id_node, kode_kanal, total_energi_wh, jumlah_sampel)
SELECT strftime('%Y-%m-%d %H:00:00', p.waktu_pembacaan),
       p.id_node, k.kode_kanal,
       SUM(COALESCE(k.energi_wh, 0)), COUNT(k.energi_wh)
FROM data_pembacaan AS p
JOIN data_kanal AS k ON k.id_pembacaan = p.id_pembacaan
GROUP BY strftime('%Y-%m-%d %H:00:00', p.waktu_pembacaan),
         p.id_node, k.kode_kanal;
COMMIT;

SELECT COUNT(*) AS jumlah_ringkasan FROM profil_kanal_per_jam;

-- Pemeriksaan status WAL:
PRAGMA journal_mode;
PRAGMA integrity_check;
