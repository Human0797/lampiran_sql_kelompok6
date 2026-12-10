-- 02_pemuatan_data_profil_b.sql
-- Sesuaikan path file. Aktifkan LOCAL INFILE pada client/server bila diperlukan.
-- Jalankan setelah 01_skema_profil_b.sql pada database kosong.
USE konsumsi_listrik;

TRUNCATE TABLE tabel_penampung;

LOAD DATA INFILE '/opt/lampp/temp/household_power_consumption.txt'
INTO TABLE tabel_penampung
CHARACTER SET utf8
FIELDS TERMINATED BY ';'
OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(
  tanggal_sumber, waktu_sumber, daya_aktif_global, daya_reaktif_global,
  tegangan, arus_global, sub_metering_1, sub_metering_2, sub_metering_3
);

SELECT COUNT(*) AS jumlah_baris_sumber FROM tabel_penampung;

-- Untuk pemuatan ulang dari awal, kosongkan tabel turunan dahulu.
-- Jangan menjalankan bagian ini pada database produksi yang berisi data penting.
DELETE FROM profil_kanal_per_jam;
DELETE FROM data_kanal;
DELETE FROM data_pembacaan;

-- Nomor urut mengikuti timestamp asli dataset hanya untuk menjaga urutan baris.
-- Timestamp simulasi kemudian dibentuk ulang: FLOOR((nomor-1)/50)*5 detik.
-- Node dibagikan round-robin: MOD(nomor-1,50)+1.
START TRANSACTION;

INSERT INTO data_pembacaan (
    id_node, waktu_pembacaan,
    daya_aktif_global, daya_reaktif_global, tegangan, arus_global,
    sub_metering_1, sub_metering_2, sub_metering_3
)
SELECT
    MOD(r.nomor_urut - 1, 50) + 1 AS id_node,
    TIMESTAMPADD(
        SECOND,
        FLOOR((r.nomor_urut - 1) / 50) * 5,
        CAST('2007-01-01 00:00:00' AS DATETIME)
    ) AS waktu_pembacaan,
    CAST(NULLIF(NULLIF(TRIM(r.dayap), '?'), '') AS DECIMAL(8,4)),
    CAST(NULLIF(NULLIF(TRIM(r.dayareaktif), '?'), '') AS DECIMAL(8,4)),
    CAST(NULLIF(NULLIF(TRIM(r.tegangan), '?'), '') AS DECIMAL(8,2)),
    CAST(NULLIF(NULLIF(TRIM(r.arus), '?'), '') AS DECIMAL(8,3)),
    CAST(NULLIF(NULLIF(TRIM(r.sm1), '?'), '') AS DECIMAL(10,3)),
    CAST(NULLIF(NULLIF(TRIM(r.sm2), '?'), '') AS DECIMAL(10,3)),
    CAST(NULLIF(NULLIF(TRIM(r.sm3), '?'), '') AS DECIMAL(10,3))
FROM (
    SELECT
        ROW_NUMBER() OVER (
            ORDER BY
              STR_TO_DATE(
                CONCAT(TRIM(tanggal_sumber), ' ', TRIM(waktu_sumber)),
                '%d/%m/%Y %H:%i:%s'
              )
        ) AS nomor_urut,
        daya_aktif_global AS dayap,
        daya_reaktif_global AS dayareaktif,
        tegangan,
        arus_global AS arus,
        sub_metering_1 AS sm1,
        sub_metering_2 AS sm2,
        sub_metering_3 AS sm3
    FROM tabel_penampung
    WHERE STR_TO_DATE(
        CONCAT(TRIM(tanggal_sumber), ' ', TRIM(waktu_sumber)),
        '%d/%m/%Y %H:%i:%s'
    ) IS NOT NULL
) AS r;

COMMIT;

-- Bentuk tiga kanal virtual untuk setiap pembacaan.
START TRANSACTION;

INSERT INTO data_kanal (id_pembacaan, waktu_pembacaan, kode_kanal, energi_wh)
SELECT id_pembacaan, waktu_pembacaan, 'SM1', sub_metering_1
FROM data_pembacaan
UNION ALL
SELECT id_pembacaan, waktu_pembacaan, 'SM2', sub_metering_2
FROM data_pembacaan
UNION ALL
SELECT id_pembacaan, waktu_pembacaan, 'SM3', sub_metering_3
FROM data_pembacaan;

COMMIT;

-- Bentuk ringkasan per jam, node, dan kanal.
INSERT INTO profil_kanal_per_jam
    (jam_profil, id_node, kode_kanal, total_energi_wh, jumlah_sampel)
SELECT
    CAST(DATE_FORMAT(p.waktu_pembacaan, '%Y-%m-%d %H:00:00') AS DATETIME),
    p.id_node,
    k.kode_kanal,
    SUM(COALESCE(k.energi_wh, 0)),
    COUNT(k.energi_wh)
FROM data_pembacaan p
JOIN data_kanal k
  ON k.id_pembacaan = p.id_pembacaan
 AND k.waktu_pembacaan = p.waktu_pembacaan
GROUP BY
    CAST(DATE_FORMAT(p.waktu_pembacaan, '%Y-%m-%d %H:00:00') AS DATETIME),
    p.id_node,
    k.kode_kanal;

-- PEMERIKSAAN HASIL
SELECT COUNT(*) AS jumlah_pembacaan FROM data_pembacaan;
SELECT COUNT(*) AS jumlah_node_terpakai FROM (SELECT DISTINCT id_node FROM data_pembacaan) x;
SELECT COUNT(*) AS jumlah_baris_kanal FROM data_kanal;
SELECT MIN(waktu_pembacaan) AS waktu_awal,
       MAX(waktu_pembacaan) AS waktu_akhir
FROM data_pembacaan;

-- Setiap timestamp penuh harus memiliki 50 node; siklus terakhir dapat parsial.
SELECT waktu_pembacaan, COUNT(*) AS jumlah_node
FROM data_pembacaan
GROUP BY waktu_pembacaan
HAVING COUNT(*) <> 50
ORDER BY waktu_pembacaan
LIMIT 10;

-- Pemeriksaan jumlah nilai NULL per kolom.
SELECT
    SUM(daya_aktif_global IS NULL) AS daya_aktif_kosong,
    SUM(daya_reaktif_global IS NULL) AS daya_reaktif_kosong,
    SUM(tegangan IS NULL) AS tegangan_kosong,
    SUM(arus_global IS NULL) AS arus_kosong,
    SUM(sub_metering_1 IS NULL) AS sm1_kosong,
    SUM(sub_metering_2 IS NULL) AS sm2_kosong,
    SUM(sub_metering_3 IS NULL) AS sm3_kosong
FROM data_pembacaan;

-- Audit kanal yatim secara logis (pengganti FK karena tabel induk dipartisi).
SELECT COUNT(*) AS kanal_tanpa_induk
FROM data_kanal k
LEFT JOIN data_pembacaan p
  ON p.id_pembacaan = k.id_pembacaan
 AND p.waktu_pembacaan = k.waktu_pembacaan
WHERE p.id_pembacaan IS NULL;

-- Jumlah siklus 5 detik dan estimasi durasi simulasi.
SELECT
    COUNT(DISTINCT waktu_pembacaan) AS jumlah_siklus,
    TIMESTAMPDIFF(SECOND, MIN(waktu_pembacaan), MAX(waktu_pembacaan)) AS durasi_detik
FROM data_pembacaan;
