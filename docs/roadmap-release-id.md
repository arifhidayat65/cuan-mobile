# Cuan Mobile 1.1.0 (4) — panduan uji internal

## Fitur yang dapat dicoba

- Home → ikon mata untuk menyamarkan saldo Home dan Accounts. Ini tidak menyembunyikan nominal transaksi. Untuk membatasi tangkapan layar Android, buka Pengaturan → Lindungi tampilan.
- Pengaturan → Personalisasi untuk memindahkan dan menyembunyikan kartu, memilih grafik atau daftar harian, mengatur menu dan mengizinkan tampilan saldo pada widget. Home tetap tersedia. Ketuk ikon transaksi berkategori untuk mengubah tampilan kategori.
- Pengaturan → Ikuti tema sistem. Pilihan warna tetap terpisah dari mode. Tentang Cuan membaca versi paket terpasang.
- Activity → ikon kalender untuk laporan dan filter tanggal, kategori, rekening dan nominal. Tanda + dan − menandai hari transaksi. Ketuk tanggal untuk melihat daftar. Filter diterapkan pada daftar di bawah kalender dan ekspor. PDF dan Excel tidak dienkripsi.
- Assistant → ikon analisis untuk membuka laporan dengan pola pengeluaran, perbandingan bulanan, estimasi linear, contoh penghematan dan indikasi duplikat. Ini dihitung pada perangkat dari transaksi yang dimuat. Tidak ada permintaan model AI tambahan. Periksa kelengkapan data sebelum mengandalkan hasil.
- Activity → tambah transaksi → pemindai struk membaca total berhuruf Latin. Konfirmasi nilai, rekening dan kategori sebelum menyimpan. Ketuk transaksi tersimpan untuk melampirkan foto lokal. Foto terenkripsi tidak disinkronkan.
- Activity → tambah transaksi → Simpan draf offline. Perangkat harus sudah mengenali akun saat online. Gunakan ikon awan untuk meninjau dan mengirim satu per satu. Periksa riwayat jika koneksi terputus saat penyimpanan.
- Ketuk transaksi → Hapus transaksi. Setelah konfirmasi, Urungkan tersedia enam detik sebelum permintaan penghapusan dikirim.
- Pengaturan → Cadangan & pemulihan. Format .cuan menggunakan Argon2id dan AES-GCM. JSON lama juga bisa dipilih. Impor memvalidasi baris, melewati ID yang sudah dimuat dan menyiapkan draf transaksi. Impor tidak memulihkan profil, rekening, anggaran, foto atau seluruh basis data. Maksimum 8 MB dan 2.000 transaksi. Simpan sandi cadangan terpisah.
- Pengaturan → PIN aplikasi, Kunci otomatis, Lindungi tampilan. PIN enam angka disimpan sebagai verifier. Pilihan jeda adalah langsung, 30 detik, 1 menit dan 5 menit. Perlindungan tampilan Android aktif secara bawaan.
- Widget Android ditambahkan dari peluncur sistem. Saldo disamarkan secara bawaan. Mengaktifkan tampilan saldo membuatnya terlihat di luar aplikasi. Masuk kembali perlu persetujuan baru untuk menampilkan saldo.

## Prasyarat sebelum distribusi

1. Validasi kontrak Better Auth di server aktif menggunakan akun uji dan database nonproduksi. Basis rute adalah /auth/api. Uji get-session, list-sessions, revoke-session, revoke-sessions, request-password-reset, reset-password, delete-user dan two-factor. Aktifkan email pemulihan dan verifikasi penghapusan, migrasi 2FA dan penghapusan data turunan. Periksa sesi lama, kode cadangan, pembatalan dan pemulihan akun.
2. Verifikasi /api/transactions, /api/backup/export, /api/fcm-tokens dan otorisasi akun. Uji restore dari contoh riil yang disamarkan. Konfirmasi bahwa pemilik lain tidak dapat mengakses transaksi tersebut. Jangan menjalankan penghapusan pada data produksi.
3. Sediakan google-services.json Android untuk com.cuan.app lalu bangun ulang. Uji pengiriman FCM. Peringatan sesi lokal membandingkan daftar sesi saat dibuka dan kembali aktif, dengan jeda satu menit. Peringatan ketika aplikasi tertutup memerlukan event login berhasil di server dan pengiriman email atau push.
4. Verifikasi alamat dukungan, kebijakan privasi, pemroses AI dan masa retensi aktual. Lengkapi dan publikasikan halaman web/hapus-akun.html serta kebijakan privasi dengan domain resmi, lalu isi Data safety Play Console. Halaman permintaan email lokal belum dipublikasikan.
5. Uji pembaruan, PIN, biometrik, kamera, galeri, widget, izin, penguncian, laporan dan akun uji di perangkat fisik. Pastikan kunci upload dan nomor versi sesuai Play Console. Periksa hasil internal testing sebelum rilis publik.
