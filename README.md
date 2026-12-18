# Shareasa

Aplikasi Flutter untuk berbagi makanan, donasi pangan, dan penyaluran Fidyah yang menghubungkan **Donatur**, **Mitra UMKM**, dan **Penerima Manfaat**. Tampilan dan alur mengikuti prototipe HTML `shareasa-prototype-new` (64 layar).

## Anggota Kelompok

| No | Nama | NIM | Username GitHub |
| :---: | :--- | :---: | :--- |
| 1 | Safira Dewi Azzahra | 5051241005 | [@safiiiraadewii](https://github.com/safiiraadewii) |
| 2 | Bima Saputra | 5051241006 | [@sapirebahan](https://github.com/sapirebahan) |
| 3 | Achlano Affan Rasyad | 5051241031 | [@achffan](https://github.com/achffan) |
| 4 | Kania Putri Baihakim | 5051241032 | [@buyungnh](https://github.com/buyungnh) |
| 5 | Muhkamad Ervan Diantoro | 5051241018 | [@ervan10](https://github.com/ervan10) |
| 6 | Hayyu Izza M Shidqi | 5051241024 | [@hayyuizza](https://github.com/hayyuizza) |


## Menjalankan aplikasi

Kebutuhan: Flutter 3.47+ (Dart 3.13+), Android SDK atau emulator.

```bash
flutter pub get
flutter run                 # mode data contoh (default)
flutter test                # 54 test widget & unit
flutter analyze
```

### Cara mencoba

Di halaman **Login**, tekan salah satu tombol **Masuk Cepat Demo**: Donatur, UMKM, atau Penerima. Mode demo memakai data contoh di memori, tidak menyentuh database, dan data kembali seperti semula saat aplikasi ditutup.

Akun demo yang sama juga bisa diketik manual dengan kata sandi `shareasa123`:

| Peran | Email |
|---|---|
| Donatur | `nadia.kusuma@shareasa.id` |
| Mitra UMKM | `warung.ibusari@shareasa.id` |
| Penerima | `hendra.wijaya@shareasa.id` |

Akun sungguhan memakai **Supabase Auth** seperti aplikasi pada umumnya. **Daftar** ada dua langkah: (1) isi form data diri & tempat tinggal, peran (pembeli / penjual / penerima), email, dan kata sandi; (2) masukkan kode OTP yang dikirim ke email baru itu. Setelah kode cocok pengguna langsung masuk. **Masuk** berikutnya cukup dengan email + kata sandi, tanpa OTP.

## Konfigurasi lingkungan

Nilai bawaan ada di [lib/core/config/env.dart](lib/core/config/env.dart). Nilai tersebut bisa diganti tanpa mengubah kode:

```bash
flutter run --dart-define-from-file=env.json
```

Lihat [env.example.json](env.example.json) untuk contoh isinya.

| Variabel | Bawaan | Arti |
|---|---|---|
| `SUPABASE_URL` | project Shareasa | URL project Supabase |
| `SUPABASE_PUBLISHABLE_KEY` | publishable key Shareasa | Kunci klien (aman di aplikasi, dilindungi RLS) |
| `USE_MOCK_DATA` | `true` | `false` = katalog dan transaksi dibaca/ditulis ke Supabase |

**Jangan pernah** menaruh *service-role key* atau *secret key* di aplikasi.

## Arsitektur

```
lib/
├── main.dart / app.dart        inisialisasi Supabase, ProviderScope, MaterialApp.router
├── core/
│   ├── config/                 Env (dart-define)
│   ├── theme/                  token warna & tipografi dari css/variables.css
│   ├── routing/                GoRouter: guard login & peran, bottom nav per peran
│   ├── utils/                  format Rupiah/tanggal, validator (js/validation.js)
│   ├── services/               provider Supabase & SharedPreferences
│   └── widgets/                ~20 komponen bersama (tombol, kartu, form, timeline, dialog…)
├── shared/
│   ├── models/                 Profile, Umkm, FoodProduct, Donation, FoodRequest, Chat, Notifikasi
│   ├── data/                   data contoh, repository Supabase, pemetaan kolom, SyncService
│   ├── state/app_store.dart    satu-satunya tempat data diubah (setara state.js)
│   └── widgets/                kartu makanan/donasi/permintaan, badge status, tombol notifikasi
└── features/
    ├── auth/        AUTH-01..05   splash, onboarding, login (email + sandi), daftar 2 langkah (form → OTP), lupa sandi
    ├── donor/       DON-01..11,20 dasbor, jelajah, detail, status, pelacakan, bukti & e-struk, riwayat
    ├── donation/    DON-05..07    form, ringkasan, konfirmasi donasi
    ├── fidyah/      DON-12..16    info, kalkulator, form bayar, ringkasan, status
    ├── umkm/        UMKM-01..11   dasbor, produk (CRUD), stok, distribusi, permintaan, status + bukti
    ├── beneficiary/ PEN-01..12    dasbor, katalog, cari, filter, permintaan, QR pengambilan, riwayat
    ├── catalog/     DON-04/PEN-06 profil UMKM (dipakai bersama)
    ├── profile/     profil, edit profil, pengaturan, logout (semua peran)
    ├── notification/ GEN-01..02   pusat & detail notifikasi
    ├── chat/        CHAT-01..02   kotak chat & ruang chat per transaksi
    ├── info/        GEN-05..08    FAQ, tentang, syarat, privasi
    └── directory/   DIR-01..03    direktori Surabaya: 57 lembaga penerima & 47 vendor UMKM
```

- **State management:** Riverpod 3 (`Notifier`). `AppStore` memegang semua data. `AuthController` memegang sesi dan peran.
- **Navigasi:** GoRouter. Setiap peran punya `StatefulShellRoute` sendiri. Layar detail tampil penuh di atas bottom nav, seperti di prototipe. Rute peran lain otomatis dialihkan ke beranda peran sendiri.
- **Alur data:** UI memanggil `AppStore`, perubahan langsung tampil, lalu `SyncService` meneruskannya ke Supabase lewat RPC atau tabel (hanya untuk akun asli saat `USE_MOCK_DATA=false`). Kalau server menolak, muncul snackbar dan data dimuat ulang.

## Supabase

Skema yang dibutuhkan ada di [supabase/migrations/20261129120000_shareasa_prototype_schema.sql](supabase/migrations/20261129120000_shareasa_prototype_schema.sql). Migration ini hanya **menambah** (tidak ada data yang dihapus):

- Memperluas `profiles` (peran `penerima`, kota, alamat, poin…), `umkm` (pemilik, jam buka, halal…), `products` (stok, kategori, ketersediaan…), dan `orders` (dipakai untuk donasi & fidyah: kode, linimasa, bukti, rating…).
- Tabel baru: `food_requests`, `notifications`, `chat_messages`, semuanya dengan RLS.
- RPC `SECURITY DEFINER` yang memvalidasi di server: `create_food_donation`, `create_fidyah`, `update_order_status`, `complete_order_with_proof`, `rate_order`, `request_food_portions` (mengunci stok agar tidak rebutan), dan `update_request_status`.
- Notifikasi dibuat otomatis oleh server, bucket Storage (`product-images`, `proof-photos`, `avatars`), dan Realtime.
- Perbaikan peringatan keamanan advisor pada `handle_new_user`.

Langkah mengaktifkan data server:

1. Terapkan kedua migration berurutan (lewat Supabase Dashboard → SQL Editor, atau `supabase db push`): skema utama di atas, lalu [20261205130000_email_terdaftar_akun_selesai.sql](supabase/migrations/20261205130000_email_terdaftar_akun_selesai.sql) yang hanya menambah/mengganti fungsi `email_terdaftar`. Versi sebelumnya (`20261205120000_cek_email_terdaftar.sql`) boleh dilewati karena digantikan file ini. Lalu [20261206090000_sinkron_identitas_auth.sql](supabase/migrations/20261206090000_sinkron_identitas_auth.sql) agar kolom **Display name** & **Phone** di Authentication → Users terisi dari profil (nama & no HP; nomor HP tidak diverifikasi SMS).
2. Jalankan aplikasi dengan `--dart-define=USE_MOCK_DATA=false`.
3. Daftar akun baru per peran. Akun UMKM otomatis dibuatkan baris toko di tabel `umkm`.

### Daftar dengan verifikasi kode OTP email

Kode OTP **hanya** dipakai untuk email yang belum terdaftar, saat mendaftar:

1. **Form Daftar** (`/register`): data diri & tempat tinggal, peran (Pembeli / Donatur, Penjual / Mitra UMKM, Penerima Manfaat, dengan isian tambahan per peran), email, kata sandi & konfirmasi. Form memanggil RPC `email_terdaftar`; email yang sudah dipakai akun lain ditolak di kolom email tanpa mengirim apa pun. Bila lolos, `signInWithOtp` (`shouldCreateUser: true`) membuat akun dengan metadata `nama_lengkap`, `no_hp`, `role`, `pendaftaran_id`, sehingga trigger `handle_new_user` langsung membuat profil dengan peran yang dipilih, lalu mengirim kode.
2. **Verifikasi Email** (`/register/verify`, halaman terpisah): kode dicocokkan dengan `verifyOTP`, kata sandi disimpan dengan `updateUser` (+ `pendaftaran_selesai: true`), lalu kota, alamat, dan jumlah anggota keluarga disimpan ke `profiles`. Data toko UMKM dipakai saat baris `umkm` dibuat.

Aturan:

- **Satu email = satu akun.** Bila RPC belum diterapkan, email lama tetap ditolak setelah kode cocok (akun tanpa `pendaftaran_id` yang sama dianggap akun lain, sesinya ditutup, kata sandi & profilnya tidak diubah).
- Pendaftaran yang kodenya tidak pernah dimasukkan tidak mengunci email: pemilik email bisa mengisi form lagi dan menyelesaikannya.
- Peran tidak bisa diganti setelah kode pertama terkirim, karena kolom `role` dikunci trigger `protect_profile_fields`.
- **Yang sudah punya akun tidak mengisi form lagi.** **Mulai Sekarang**, selesai onboarding, dan setelah keluar selalu membuka halaman **Masuk** (email + kata sandi), lalu langsung ke beranda. Form Daftar hanya dibuka lewat "Belum punya akun? Daftar Sekarang". Sesi yang masih tersimpan langsung membuka beranda.
- **Masuk** (`/login`) memakai email + kata sandi, tanpa OTP. Akun demo `@shareasa.id` tidak memakai OTP.

Pengaturan sekali di Supabase Dashboard:

1. **Authentication → Emails → Templates → Magic Link**: ganti subjek menjadi `Kode Verifikasi Pendaftaran Shareasa` dan isinya dengan [supabase/templates/magic_link_otp.html](supabase/templates/magic_link_otp.html). Isi template wajib memuat `{{ .Token }}`. Template bawaan hanya berisi tautan, sehingga email tidak memuat kode. Custom SMTP (mis. Gmail) harus aktif dulu agar template bisa diubah.
1. **Authentication → Emails → Templates → Reset Password**: subjek `Kode Pemulihan Kata Sandi Shareasa`, isi dengan [supabase/templates/reset_password_otp.html](supabase/templates/reset_password_otp.html). Dipakai **Lupa Kata Sandi**: email → kode angka → kata sandi baru (`resetPasswordForEmail` → `verifyOTP(type: recovery)` → `updateUser`), lalu masuk lagi dengan kata sandi baru.
2. Layanan email bawaan Supabase **hanya mengirim ke email anggota tim organisasi** proyek dan batas kirimnya kecil (beberapa email per jam). Untuk pengguna umum, pasang SMTP sendiri di **Authentication → Emails → SMTP Settings**.
3. Satu email hanya bisa meminta kode baru setiap 60 detik (aplikasi menampilkan hitung mundur). Panjang kode mengikuti pengaturan proyek (bawaan 6 digit); aplikasi menerima 6–10 digit.

## Status fitur

| Area | Status |
|---|---|
| 64 layar prototipe | ✅ Semua dibuat ulang dengan widget Flutter asli. AUTH-06 (Pilih Peran) dan AUTH-07 (Profil Awal) kini digabung ke form Daftar + OTP |
| Daftar 2 langkah (form → kode OTP email) | ✅ Dibuat & diuji dengan layanan tiruan · 🟡 belum diuji dengan email asli (perlu template Magic Link berisi `{{ .Token }}`) |
| Masuk (email + kata sandi) / keluar | ✅ Supabase Auth (+ login demo) |
| Lupa kata sandi (kode angka) | ✅ Dibuat & diuji dengan layanan tiruan · 🟡 perlu template Reset Password berisi `{{ .Token }}` |
| Katalog, donasi, fidyah, permintaan, chat, notifikasi | ✅ Data contoh (demo) & data server Supabase (migration sudah diterapkan 1 Des 2026) |
| Pembayaran donasi & fidyah | 🟡 **Simulasi** (`status_bayar = 'simulasi'`), belum ada payment gateway |
| Peta pelacakan (DON-09) | 🟡 Ilustrasi simulasi, bukan GPS sungguhan |
| Upload foto produk & bukti | ✅ Kamera/galeri · 🟡 unggah ke Supabase Storage sudah disiapkan, belum diuji manual |
| Foto profil (avatar) | ✅ Ketuk avatar di halaman Profil → kamera/galeri → bucket `avatars` (folder `<id-akun>/`) + `profiles.avatar_url`; akun demo hanya pratinjau lokal · 🟡 belum diuji unggah sungguhan |
| Notifikasi sistem | 🟡 Realtime tanpa Firebase: notifikasi baru di tabel `notifications` langsung memuat ulang data dan muncul sebagai notifikasi Chrome/Android selama aplikasi terbuka atau di latar belakang (izin lewat tombol **Aktifkan** di halaman Notifikasi atau sakelar Notifikasi Push di Pengaturan). Push saat aplikasi tertutup total (FCM) belum. |

## Direktori Surabaya (data contoh)

Diambil dari dokumen tim "Vendor UMKM & Penerima Donasi Shareasa Surabaya" (lokasi: Google Maps), disimpan statis di [lib/shared/data/surabaya_directory.dart](lib/shared/data/surabaya_directory.dart):

- **57 lembaga penerima**: 36 panti asuhan, 6 panti werdha, 15 rusunawa (alamat, telepon, koordinat, bantuan yang cocok).
- **47 vendor UMKM** dalam 5 kategori: katering (10), beras & sembako (16), kurma (5), alat tulis (6), konveksi & seragam (10).
- **Vendor terdekat** per lembaga per kategori, dengan perkiraan jarak jalan dari dokumen.

Dibuka lewat kartu "Lembaga Penerima Surabaya" di beranda donatur atau menu **Direktori Surabaya** di profil semua peran. Donatur bisa memilih lembaga sebagai **tujuan donasi atau fidyah**. Untuk donasi makanan, tujuan ikut tersimpan di server (baris terakhir `orders.catatan`). Untuk fidyah, tujuan baru tersimpan di aplikasi, karena RPC `create_fidyah` belum menerima parameter tujuan.

Lembaga dan vendor ditandai **belum terverifikasi / belum bergabung**. Vendor belum punya akun dan produk di aplikasi, jadi belum bisa menerima pesanan.

## Wilayah pengguna & Google Maps

- **Scope: Surabaya saja** (proyek tugas). Form Daftar memilih dari 31 kecamatan Surabaya (disimpan sebagai "<Kecamatan>, Surabaya"), pilihan wilayah donatur hanya Surabaya Pusat/Utara/Timur/Selatan/Barat, dan data contoh (toko, makanan, profil demo) berlokasi di Surabaya.
- **Daftar sesuai kota.** Beranda, katalog, form donasi, dan pilihan UMKM fidyah hanya menampilkan UMKM & paket di kota profil pengguna. Bila belum ada mitra, tampil "Belum Ada Mitra UMKM di Surabaya" dengan arahan ke vendor di Direktori. Per 6 Des 2026 UMKM di database server masih tercatat Bandung/kosong, jadi akun asli belum melihat paket sampai ada penjual Surabaya yang mendaftar.
- **Google Maps sungguhan tanpa API key** (`lib/core/utils/maps.dart`, URL resmi `google.com/maps/dir`/`search`): tombol rute di Live Tracking (UMKM → lembaga tujuan), detail lembaga (rute dari lokasi GPS pengguna), detail vendor, detail toko UMKM, dan info pengambilan penerima. Membuka aplikasi Google Maps bila terpasang, atau web Google Maps.
- **Jarak seperti ShopeeFood.** Tombol **Gunakan Lokasi** (Beranda Donatur, Katalog, Beranda Penerima) mengambil GPS pengguna (geolocator), lalu tiap UMKM menampilkan jarak garis lurus ("850 m", "1,2 km") dan katalog bisa diurutkan dari yang terdekat. Koordinat toko diisi penjual sendiri lewat **Edit Informasi UMKM → Pakai Lokasi Saat Ini sebagai Lokasi Toko** (`umkm.lat`/`lng`). Toko tanpa koordinat tampil tanpa jarak; filter jarak penerima tidak menyembunyikannya.
- **Koordinat 47 vendor Direktori** belum ada di dokumen tim. Tim mengisinya dari Google Maps di [docs/vendor_koordinat.csv](docs/vendor_koordinat.csv), lalu dimasukkan ke [lib/shared/data/vendor_coordinates.dart](lib/shared/data/vendor_coordinates.dart); setelah itu kartu vendor menampilkan jarak dari pengguna. Kartu lembaga sudah menampilkan jarak karena koordinatnya ada di dokumen.
- **Belum ada:** peta Google di dalam aplikasi (butuh API key + billing Google Cloud) dan lokasi kurir bergerak sungguhan (butuh fitur bagikan GPS dari penjual/relawan). Peta di halaman Live Tracking masih ilustrasi simulasi.

## Keputusan bisnis yang belum dikonfirmasi

Nilai-nilai berikut diambil dari prototipe dan **ditandai di aplikasi** sebagai belum diverifikasi. Mohon dikonfirmasi kelompok sebelum dipakai untuk transaksi nyata:

1. **Tarif fidyah**: kalkulator masih memakai Rp45.000 / 60.000 / 75.000 per hari (prototipe) dan konversi 1 porsi = Rp20.000. Dokumen vendor tim menyebut Rp65.000 per hari per orang (acuan BAZNAS 2026); nilai itu baru ditampilkan di direktori, belum dipakai menghitung.
2. **Payment gateway**: Midtrans atau Xendit (lewat Supabase Edge Function).
3. **Poin donatur**: 10 poin per porsi. Kegunaan poin belum ditentukan.
4. **Verifikasi UMKM & penerima**: siapa yang memverifikasi, dan apakah perlu peran admin.
5. **Batas permintaan penerima**: sekarang maksimal 3 porsi per permintaan; batas harian belum ada.
6. **Donasi makanan langsung** (dari donatur, tanpa UMKM): siapa yang menjemput. Saat ini dicatat secara lokal saja.
7. **Kontak dukungan**: email dan WhatsApp di halaman FAQ masih contoh.

## Keterbatasan yang diketahui

- Data contoh hanya tersimpan di memori selama aplikasi berjalan.
- Jarak UMKM pada data server bernilai 0 karena koordinat belum diisi; filter jarak penerima baru berguna setelah `umkm.lat/lng` diisi.
- Balasan chat otomatis hanya ada di mode demo, dan diberi label simulasi.
- Realtime sudah diaktifkan di database, tapi aplikasi masih memuat ulang data setelah setiap aksi; belum berlangganan perubahan secara langsung.

## Pengujian

```bash
flutter test
```

| File | Cakupan |
|---|---|
| `test/widget_test.dart` | splash, onboarding, validasi login, login demo 3 peran, validasi form daftar & isian per peran |
| `test/donor_flow_test.dart` | donasi sampai status, kalkulator & pembayaran fidyah, pelacakan, guard peran |
| `test/umkm_flow_test.dart` | tambah produk + validasi, setujui/tolak permintaan, unggah bukti |
| `test/beneficiary_flow_test.dart` | permintaan (maks. 3 porsi, kode SHR), konfirmasi terima, logika filter |
| `test/shared_features_test.dart` | notifikasi, chat, edit profil, ganti peran & keluar (tombol bawah Profil, ikon di kepala Profil, Pengaturan), FAQ, semua tab utama |
| `test/supabase_mappers_test.dart` | pemetaan kolom & status database ↔ model |
| `test/directory_test.dart` | keutuhan data direktori, filter, simpan tujuan di catatan, alur donasi ke lembaga |
| `test/signup_otp_test.dart` | daftar 2 langkah: form → halaman verifikasi, kode salah, peran terkunci, kata sandi tersimpan lalu masuk dengan sandi, email terdaftar ditolak (dengan & tanpa RPC), pendaftaran tertunda bisa diulang, akun demo, lupa kata sandi dengan kode |
| `test/local_area_test.dart` | kunci kota, tautan Google Maps, filter UMKM per kota & arahan Direktori , jarak haversine, lokasi toko, templat koordinat vendor |
