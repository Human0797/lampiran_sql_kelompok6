-- 03_workload.sql
USE konsumsi_listrik;

-- A. KONDISI SEBELUM INDEKS TAMBAHAN
-- ============================================================
-- Hapus indeks yang akan diuji agar hasil BEFORE benar-benar tanpa indeks itu.
-- uq_node_waktu (id_node, waktu_pembacaan) tetap ada dari skema awal.
ALTER TABLE data_pembacaan
    DROP INDEX IF EXISTS idx_pembacaan_waktu,
    DROP INDEX IF EXISTS idx_pembacaan_daya_aktif,
    DROP INDEX IF EXISTS idx_pembacaan_tegangan;

-- Q1: rentang waktu (contoh satu minggu pertama simulasi).
EXPLAIN
SELECT waktu_pembacaan, id_node,
       daya_aktif_global, tegangan, arus_global
FROM data_pembacaan
WHERE waktu_pembacaan >= '2007-01-01 00:00:00'
  AND waktu_pembacaan <  '2007-01-08 00:00:00'
ORDER BY waktu_pembacaan, id_node;

-- Q2: agregasi per node dan jam untuk setiap kanal (satu minggu).
EXPLAIN
SELECT DATE_FORMAT(p.waktu_pembacaan, '%Y-%m-%d %H:00:00') AS jam,
       p.id_node,
       k.kode_kanal,
       SUM(COALESCE(k.energi_wh, 0)) AS total_energi_wh,
       COUNT(k.energi_wh) AS jumlah_sampel
FROM data_pembacaan AS p
JOIN data_kanal AS k
  ON k.id_pembacaan = p.id_pembacaan
 AND k.waktu_pembacaan = p.waktu_pembacaan
WHERE p.waktu_pembacaan >= '2007-01-01 00:00:00'
  AND p.waktu_pembacaan <  '2007-01-08 00:00:00'
GROUP BY DATE_FORMAT(p.waktu_pembacaan, '%Y-%m-%d %H:00:00'),
         p.id_node, k.kode_kanal
ORDER BY jam, p.id_node, k.kode_kanal;

-- Q3: pencarian anomali dengan ambang contoh, bukan label resmi dataset.
EXPLAIN
SELECT id_pembacaan, id_node, waktu_pembacaan,
       daya_aktif_global, tegangan
FROM data_pembacaan
WHERE daya_aktif_global > 5.0
   OR tegangan < 200.0
   OR tegangan > 250.0
ORDER BY waktu_pembacaan;

-- Jalankan query Q1, Q2, Q3 di atas tanpa EXPLAIN juga untuk mengukur waktu.
-- Catat waktu eksekusi aktual dari client; jangan mengarang angka.

-- B. PEMBUATAN INDEKS
-- ============================================================
-- Q1: indeks waktu untuk pencarian rentang.
-- Q3: indeks terpisah untuk masing-masing kolom kondisi anomali.
ALTER TABLE data_pembacaan
    ADD INDEX idx_pembacaan_waktu (waktu_pembacaan),
    ADD INDEX idx_pembacaan_daya_aktif (daya_aktif_global),
    ADD INDEX idx_pembacaan_tegangan (tegangan);


-- C. KONDISI SESUDAH INDEKS
-- ============================================================

-- Q1 sesudah indeks waktu.
EXPLAIN
SELECT waktu_pembacaan, id_node,
       daya_aktif_global, tegangan, arus_global
FROM data_pembacaan
WHERE waktu_pembacaan >= '2007-01-01 00:00:00'
  AND waktu_pembacaan <  '2007-01-08 00:00:00'
ORDER BY waktu_pembacaan, id_node;

-- Q2 sesudah indeks. Indeks waktu membantu penyaringan pada tabel pembacaan;
-- indeks kanal yang sudah ada membantu penggabungan berdasarkan waktu/id.
EXPLAIN
SELECT DATE_FORMAT(p.waktu_pembacaan, '%Y-%m-%d %H:00:00') AS jam,
       p.id_node,
       k.kode_kanal,
       SUM(COALESCE(k.energi_wh, 0)) AS total_energi_wh,
       COUNT(k.energi_wh) AS jumlah_sampel
FROM data_pembacaan AS p
JOIN data_kanal AS k
  ON k.id_pembacaan = p.id_pembacaan
 AND k.waktu_pembacaan = p.waktu_pembacaan
WHERE p.waktu_pembacaan >= '2007-01-01 00:00:00'
  AND p.waktu_pembacaan <  '2007-01-08 00:00:00'
GROUP BY DATE_FORMAT(p.waktu_pembacaan, '%Y-%m-%d %H:00:00'),
         p.id_node, k.kode_kanal
ORDER BY jam, p.id_node, k.kode_kanal;

-- Q3 sesudah indeks kolom daya dan tegangan.
EXPLAIN
SELECT id_pembacaan, id_node, waktu_pembacaan,
       daya_aktif_global, tegangan
FROM data_pembacaan
WHERE daya_aktif_global > 5.0
   OR tegangan < 200.0
   OR tegangan > 250.0
ORDER BY waktu_pembacaan;

-- Pemeriksaan indeks yang terpasang:
SHOW INDEX FROM data_pembacaan;
SHOW INDEX FROM data_kanal;
