# UCI Household Electric Power Consumption – Paket Database

Paket SQL ini menggunakan **file dataset yang diunggah: `individual+household+electric+power+consumption.zip`**. ZIP tersebut berisi satu file bernama `household_power_consumption.txt`.

## Spesifikasi laptop penguji
- Laptop: Thinkpad X280
- CPU: Intel i5-8250U
- GPU: Intel HD 620
- Ram : 8 GB DDR4 / 8 GB Swap
- Storage: M.2 NVME SSD 512 GB
- Distro: Cachy Os
- Kernel: Linux 7.3.6-3-cachyos
- MariaDB: 13.1.2-MariaDB, client 15.2 for Linux (x86_64) using readline 5.1
- XAMPP: XAMPP for Linux 8.2.12
- PHP: PHP Version 8.2.12



## Hasil pemeriksaan dataset asli

- File data: household_power_consumption.txt
- Jumlah baris data: 2.075.259 
- Jumlah kolom: 9 
- Pemisah kolom: Titik koma (`;`) 
- Desimal: Titik (`.`) 
- Periode: 16/12/2006 sampai 26/11/2010 
- Penanda data hilang: `?` 

Kolom sumber: `Date`, `Time`, `Global_active_power`, `Global_reactive_power`, `Voltage`, `Global_intensity`, `Sub_metering_1`, `Sub_metering_2`, `Sub_metering_3`.

Pada enam kolom pengukuran pertama setelah tanggal dan waktu (Global_active_power sampai Sub_metering_2), terdapat 25.979 nilai `?`. Kolom `Sub_metering_3` tidak memiliki nilai `?` pada file yang diperiksa. Skrip pemuatan mengubah `?` menjadi SQL `NULL`.

## Isi paket

1. `README.md`  Versi DB, urutan menjalankan, dan keterangan dataset 
2. `01_schema.sql`  DDL database, tabel, kunci, constraint, dan mesin penyimpanan 
3. `02_load.sql`  Pemuatan file TXT asli, pembersihan nilai `?`, transaksi besar, pemetaan kanal 
4. `03_workload.sql`  Query rentang waktu, agregasi kanal per jam, dan pencarian kandidat anomali sebelum/sesudah indeks 
5. `04_security.sql`  Role dan GRANT hak minimum 
6. `05_objects.sql`  Stored procedure ringkasan konsumsi per jam 
7. '06_sqlite.sql`  Skema dan uji SQLite dengan mode WAL 

## Persiapan

1. Ekstrak ZIP dataset yang diunggah.
2. Pastikan file `household_power_consumption.txt` sudah tersedia.
3. Gunakan MySQL 8.0+ (disarankan) atau MariaDB yang mendukung `LOAD DATA INFILE`.

## Urutan menjalankan

1. Jalankan `01_schema.sql`.
2. Buka `02_load.sql`, ganti path contoh pada `LOAD DATA LOCAL INFILE` dengan lokasi lengkap file `household_power_consumption.txt`, lalu jalankan.
3. Pastikan jumlah data di `household_readings` mendekati 2.075.259 baris. Jumlah akhir dapat lebih kecil bila ada baris tanggal/waktu tidak valid; data hilang pada kolom pengukuran tidak menghapus baris.
4. Jalankan `03_workload.sql`.
5. Jalankan `04_security.sql` sebagai administrator MySQL. 
6. Jalankan `05_objects.sql`.
7. Jalankan `06_sqlite.sql` pada database SQLite terpisah. File ini menyiapkan skema SQLite; impor data TXT ke SQLite perlu dilakukan melalui proses impor/ETL yang mengubah format sumber dengan benar.

## Pemetaan kanal

Dataset tidak mempunyai kolom `node` atau ID node. Untuk memenuhi kebutuhan analisis “per node”, skrip memperlakukan tiga kolom sub-metering sebagai kanal virtual:
- `SM1` berasal dari `Sub_metering_1`
- `SM2` berasal dari `Sub_metering_2`
- `SM3` berasal dari `Sub_metering_3`

## Interpretasi anomali

Query anomali menggunakan ambang eksplorasi: daya aktif di atas 5 kW atau tegangan di bawah 200 V/di atas 250 V. Ambang ini hanya contoh untuk menguji query, bukan label anomali resmi dataset.

## Catatan

Dataset berisi lebih dari dua juta baris. Pemuatan dilakukan dengan `LOAD DATA` ke tabel staging, lalu dipindahkan ke tabel utama dalam transaksi besar, bukan satu `COMMIT` per baris. Lama pemuatan bergantung pada perangkat, laptop saya pribadi 10 menit untuk memuat .txt pada mariadb, dan 3 menit untuk sqlite. 
<br>
Karena ada pembatasan dari konfigurasi php, maka wajib mengedit konfigurasi php.ini terlebih dahulu.