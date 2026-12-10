-- 04_keamanan.sql
-- Jalankan sebagai administrator MySQL. Ganti kata sandi contoh.
USE konsumsi_listrik;

-- Peran untuk petugas pencatat dan pengguna dashboard.
-- Mas Rusdi sebagai pencatat
-- Mas Amba sebagai viewer dashboard
CREATE ROLE IF NOT EXISTS 'peran_pencatat'; 
CREATE ROLE IF NOT EXISTS 'peran_dashboard';

-- Petugas pencatat hanya dapat melihat dan menambahkan data.
GRANT SELECT, INSERT ON konsumsi_listrik.data_pembacaan
TO 'peran_pencatat';
GRANT SELECT, INSERT ON konsumsi_listrik.data_kanal
TO 'peran_pencatat';

-- Dashboard hanya dapat membaca data dan ringkasan.
GRANT SELECT ON konsumsi_listrik.data_pembacaan
TO 'peran_dashboard';
GRANT SELECT ON konsumsi_listrik.data_kanal
TO 'peran_dashboard';
GRANT SELECT ON konsumsi_listrik.profil_kanal_per_jam
TO 'peran_dashboard';

-- Buat akun terpisah dan gunakan kata sandi yang kuat.
CREATE USER IF NOT EXISTS 'Rusdi'@'localhost'
  IDENTIFIED BY 'RusdiNgawiXYZ123';
CREATE USER IF NOT EXISTS 'Amba'@'localhost'
  IDENTIFIED BY 'AmbaruwoPopmie987';

GRANT 'peran_pencatat' TO 'Rusdi'@'localhost';
GRANT 'peran_dashboard' TO 'Amba'@'localhost';

SET DEFAULT ROLE 'peran_pencatat' FOR 'Rusdi'@'localhost';
SET DEFAULT ROLE 'peran_dashboard' FOR 'Amba'@'localhost';

-- Kedua akun tidak diberi hak menghapus tabel, mengubah struktur,
-- membuat pengguna, atau memberikan hak akses kepada pengguna lain.
