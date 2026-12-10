-- 05_objects.sql
-- Target: MariaDB 10.4+ / InnoDB.
-- Membuat stored procedure untuk membangun ulang ringkasan energi per jam,
-- per node, dan per kanal dari data_pembacaan + data_kanal.

USE konsumsi_listrik;

DROP PROCEDURE IF EXISTS perbarui_profil_per_jam;
DELIMITER //
CREATE PROCEDURE perbarui_profil_per_jam()
BEGIN
    -- Hapus ringkasan lama, lalu bangun ulang secara konsisten.
    -- Prosedur ini dijalankan terjadwal/setelah pemuatan, bukan per baris sensor.
    START TRANSACTION;

    DELETE FROM profil_kanal_per_jam;

    INSERT INTO profil_kanal_per_jam
        (jam_profil, id_node, kode_kanal, total_energi_wh, jumlah_sampel)
    SELECT
        CAST(DATE_FORMAT(p.waktu_pembacaan, '%Y-%m-%d %H:00:00') AS DATETIME),
        p.id_node,
        k.kode_kanal,
        SUM(COALESCE(k.energi_wh, 0)),
        COUNT(k.energi_wh)
    FROM data_pembacaan AS p
    INNER JOIN data_kanal AS k
      ON k.id_pembacaan = p.id_pembacaan
     AND k.waktu_pembacaan = p.waktu_pembacaan
    GROUP BY
        CAST(DATE_FORMAT(p.waktu_pembacaan, '%Y-%m-%d %H:00:00') AS DATETIME),
        p.id_node,
        k.kode_kanal;

    COMMIT;
END//
DELIMITER ;

-- UJI 1: jalankan prosedur.
CALL perbarui_profil_per_jam();

-- UJI 2: lihat jumlah hasil ringkasan.
SELECT COUNT(*) AS jumlah_ringkasan
FROM profil_kanal_per_jam;

-- UJI 3: tampilkan beberapa hasil.
SELECT jam_profil, id_node, kode_kanal,
       total_energi_wh, jumlah_sampel
FROM profil_kanal_per_jam
ORDER BY jam_profil, id_node, kode_kanal
LIMIT 20;

-- UJI 4: cek bahwa ringkasan memiliki maksimal satu baris
-- untuk setiap kombinasi jam, node, dan kanal (dijamin oleh primary key).
SELECT jam_profil, id_node, kode_kanal, COUNT(*) AS banyak
FROM profil_kanal_per_jam
GROUP BY jam_profil, id_node, kode_kanal
HAVING COUNT(*) > 1;

-- Catatan: bila proses berhenti sebelum COMMIT, transaksi ringkasan dibatalkan.
-- Jalankan ulang CALL perbarui_profil_per_jam() untuk membangun ulang.
