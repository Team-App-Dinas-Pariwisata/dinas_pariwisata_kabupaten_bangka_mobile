# SI PARIK BANGKA Mobile

Flutter mobile client untuk aplikasi SI PARIK BANGKA yang berasal dari source web `tsconfig.zip`.

Aplikasi mobile **tidak membuat database baru**. Flutter memakai backend Next.js, MySQL, Cloudflare R2, chat, AI, validasi, dan kontrol role yang sama dengan aplikasi web. Data web dan mobile tetap sinkron karena backend web tetap menjadi sumber kebenaran.

## Fitur yang sudah dipindahkan

### Portal publik

- Beranda dengan identitas visual SI PARIK BANGKA.
- Jelajah Tempat Wisata, Kuliner, Hotel, dan Satwa Endemik.
- Detail setiap data wisata.
- Pencarian rekomendasi berbasis SAW menggunakan endpoint rekomendasi web yang sama.
- Lokasi perangkat untuk membantu kriteria jarak rekomendasi.
- Direktori terverifikasi Pelaku Ekraf, SDM Pariwisata, dan Komunitas.
- Detail lengkap profil direktori terverifikasi.
- Daftar 17 subsektor Ekonomi Kreatif dan pelaku yang telah disetujui.
- Statistik Ekraf.
- Berita dan detail berita.
- Acara dan detail acara.
- Pojok Bincang antara pengunjung dan petugas.
- Asisten AI melalui `/api/ai/chat`.
- Hasil rekomendasi dari AI dapat dibuka ke layar Pencarian Rekomendasi.
- Informasi kontak Dinas Pariwisata dan Kebudayaan Kabupaten Bangka.
- Deteksi sampah YOLO dengan kamera/galeri, GPS, pemilihan lokasi database, catatan, bounding box, dan pengiriman laporan ke backend MySQL.
- Beranda menampilkan direktori pengaju yang sudah disetujui dari Pelaku Ekraf, SDM Pariwisata, dan Komunitas.
- Loader gambar lebih tahan terhadap URL relatif/proxy Cloudflare R2 dan dapat membawa sesi backend untuk gambar privat.

### Petugas, role `pengguna`

- Login email dan kata sandi.
- Dashboard ringkasan.
- Verifikasi Pengajuan Pelaku Ekraf.
- Verifikasi Pengajuan SDM Pariwisata.
- Verifikasi Pengajuan Komunitas / Asosiasi / Lembaga.
- Setujui dan tolak pengajuan.
- Simpan alasan penolakan.
- Tandai Pelaku Ekraf yang telah disetujui sebagai unggulan.
- CRUD Berita.
- CRUD Acara.
- CRUD Tempat Wisata.
- CRUD Hotel.
- CRUD Kuliner.
- CRUD Satwa Endemik.
- Upload gambar melalui Cloudflare R2 milik backend web.
- Laporan ringkas.
- Cetak laporan ke PDF / dialog print native perangkat.
- Pengaturan profil dan perubahan kata sandi.
- Chat dengan pengunjung.
- Monitoring Deteksi: statistik, tren 7 hari, lokasi/pelapor/jenis sampah terbanyak, detail foto hasil deteksi, pencarian, dan hapus laporan.
- Hapus permanen pengajuan Ekraf/SDM/Komunitas melalui endpoint backend mobile.

### Admin, role `admin`

Mengikuti source web, area admin difokuskan pada pengelolaan akun petugas:

- Daftar akun petugas.
- Tambah petugas.
- Edit petugas.
- Aktif/nonaktif petugas.
- Ganti kata sandi petugas.
- Hapus petugas.

### Pengaju, role `pengaju`

- Login Google.
- Dashboard pengaju.
- Statistik total, dalam proses, dan disetujui.
- Riwayat pengajuan.
- Form Pelaku Ekraf empat tahap.
- Form SDM Pariwisata empat tahap.
- Form Komunitas empat tahap.
- Lookup subsektor, kecamatan, kelurahan, dan komunitas dari database yang sama.
- Upload gambar/PDF maksimal 5 MB mengikuti aturan backend web.
- Edit pengajuan dengan status `Menunggu`, `Perlu Perbaikan`, atau `Ditolak`.
- Pengajuan `Disetujui` tetap dapat dibaca tetapi tidak dapat diubah.

## Struktur project

```text
lib/
  core/                 API, tema, session, konfigurasi
  data/                 konfigurasi CRUD dan pengajuan
  models/               model user dan form
  screens/
    public/              portal publik, rekomendasi, direktori, statistik, AI
    auth/                login petugas/admin/pengaju
    staff/               dashboard, CRUD, verifikasi, laporan, chat
    admin/               kelola pengguna
    applicant/           dashboard, riwayat, form pengajuan
backend_patch/
  app/api/mobile/        endpoint tambahan untuk backend Next.js
assets/images/           aset visual dari source web
```

## Persyaratan

- Flutter SDK stabil dengan Dart 3.10 atau lebih baru. Gunakan Flutter SDK yang relatif baru agar konfigurasi Android plugin mengikuti dependency yang dipakai project.
- Android Studio untuk Android, atau Xcode untuk iOS.
- Backend Next.js SI PARIK BANGKA dari source web tetap berjalan.
- MySQL dan `.env` backend tetap memakai konfigurasi project web.

Folder platform tidak dikunci ke versi scaffold tertentu di ZIP ini. `setup_windows.bat` membuat scaffold Android. `setup.sh` membuat Android dan, jika dijalankan di macOS, juga iOS. Dengan cara ini konfigurasi Gradle, Kotlin, dan Xcode mengikuti versi Flutter SDK pada komputer Anda.

## Cara menjalankan di Windows

Setelah ZIP diekstrak, buka Terminal/CMD di folder project lalu jalankan:

```bat
setup_windows.bat
```

Script akan:

1. Membuat scaffold Android jika belum ada.
2. Menambahkan permission internet/lokasi yang dibutuhkan.
3. Mengaktifkan local HTTP untuk development Android.
4. Menjalankan `flutter pub get`.
5. Membuat `.env` dari `.env.example` jika file `.env` belum ada.

Lalu tambahkan patch API mobile ke project Next.js asli:

```bat
install_backend_patch_windows.bat D:\dinas_pariwisata_kabupaten_bangka_web
```

Jalankan backend Next.js seperti biasa. Edit `.env` jika diperlukan, lalu untuk Android Emulator jalankan:

```bat
run_android_emulator.bat
```

Atau langsung:

```bat
flutter run
```

## Linux/macOS

```bash
chmod +x setup.sh configure_native.sh install_backend_patch.sh run_android_emulator.sh
./setup.sh
./install_backend_patch.sh /path/ke/project-si-parik-nextjs
```

Edit `.env` jika diperlukan, lalu jalankan:

```bash
./run_android_emulator.sh
```

Atau langsung:

```bash
flutter run
```

## Backend patch yang perlu disalin

Patch ini **menambah endpoint mobile**, bukan mengganti endpoint web yang lama:

```text
app/api/mobile/auth/login/route.ts
app/api/mobile/auth/google/route.ts
app/api/mobile/me/route.ts
app/api/mobile/applicant/summary/route.ts
app/api/mobile/public/tourism/route.ts
app/api/mobile/public/content/route.ts
app/api/mobile/public/directory/route.ts
app/api/mobile/public/subsector/route.ts
app/api/mobile/detections/route.ts
app/api/mobile/submissions/route.ts
```

Endpoint tersebut menggunakan library project web yang sudah ada, termasuk `@/lib/auth`, `@/lib/db`, `@/lib/password`, `@/lib/session`, `@/lib/public-tourism`, `@/lib/public-content`, `@/lib/public-directory`, dan `@/lib/public-subsectors`.

Tidak ada migration database tambahan untuk Flutter.


### Endpoint tambahan untuk parity fitur terbaru

Fitur yang di-port dari `mobile_firebase` tetap menyimpan data di MySQL, sehingga aplikasi mobile memanggil backend untuk operasi berikut:

- `GET /api/mobile/detections?limit=1000` — daftar laporan deteksi untuk petugas.
- `POST /api/mobile/detections` (multipart) — simpan laporan deteksi + foto hasil bounding box ke backend/R2.
- `DELETE /api/mobile/detections` — hapus laporan deteksi dan file terkait.
- `DELETE /api/mobile/submissions` — hapus pengajuan dan file terkait.

Backend harus mengimplementasikan route tersebut dengan tabel MySQL/schema SI PARIK yang sama. Flutter tidak mengakses Firebase dan tidak membutuhkan `google-services.json`.

## Konfigurasi `.env`

Aplikasi sekarang membaca konfigurasi runtime dari file `.env`. File `.env.example` sudah disediakan. ZIP ini juga menyertakan `.env` default untuk Android Emulator.

Contoh:

```env
API_BASE_URL=http://10.0.2.2:3000
GOOGLE_SERVER_CLIENT_ID=YOUR_GOOGLE_WEB_CLIENT_ID
```

Setelah mengubah `.env`, jalankan:

```bash
flutter pub get
flutter run
```

Tidak perlu menambahkan `--dart-define`. Untuk HP fisik, ubah `API_BASE_URL` menjadi IP LAN komputer yang menjalankan Next.js, misalnya `http://192.168.1.10:3000`. Untuk production gunakan URL HTTPS backend.

Catatan keamanan: `.env` Flutter menjadi asset aplikasi dan ikut masuk ke APK/AAB. Jangan simpan password, private key, database credential, atau secret server di file ini. Base URL dan OAuth client ID adalah konfigurasi client, bukan secret server.

## API_BASE_URL

Default source Flutter:

```text
http://10.0.2.2:3000
```

`10.0.2.2` dipakai Android Emulator untuk mengakses host komputer. Untuk HP fisik dalam Wi-Fi yang sama, gunakan IP LAN komputer, misalnya:

```text
http://192.168.1.20:3000
```

Backend Next.js juga harus listen pada interface jaringan yang dapat dijangkau HP.

Untuk production gunakan HTTPS:

```text
https://siparik.domain.go.id
```

Contoh:

```bat
flutter run
```

## Google Sign-In untuk Pengaju

Backend mobile memvalidasi Google ID token lalu menghubungkannya dengan tabel `pengguna` yang sama. Isi `GOOGLE_SERVER_CLIENT_ID` pada `.env` dengan Web OAuth Client ID yang sama dengan `GOOGLE_CLIENT_ID` backend.

Package name Android yang dibuat script setup:

```text
id.go.bangka.si_parik_bangka_mobile
```

Di Google Cloud Console, buat OAuth Client ID Android untuk package tersebut dan masukkan SHA-1/SHA-256 signing key Android. Untuk iOS, buat OAuth Client ID iOS lalu masukkan konfigurasi URL scheme Google ke `ios/Runner/Info.plist` sesuai kredensial project Anda.

Login petugas/admin tidak memakai Google OAuth.

## Permission lokasi dan local HTTP

`configure_native_windows.ps1` dan `configure_native.sh` menambahkan permission lokasi. Lokasi hanya digunakan ketika pengguna menekan fungsi lokasi pada Pencarian Rekomendasi.

Untuk memudahkan backend lokal, script juga mengaktifkan `android:usesCleartextTraffic="true"`. Ini khusus development. Saat backend production sudah HTTPS, ubah menjadi `false` atau hapus atribut tersebut.

## Dependency yang dikunci

Versi dependency di `pubspec.yaml` dikunci agar `flutter pub get` menghasilkan lingkungan yang lebih konsisten. Konfigurasi `.env` menggunakan `flutter_dotenv` 6.0.1. Secure storage tetap dipin ke 10.3.1.

## Pemeriksaan dan build

Setelah dependency terpasang:

```bash
flutter analyze
flutter test
flutter run
```

Build APK release:

```bash
flutter build apk --release
```

Build AAB Play Store:

```bash
flutter build appbundle --release
```

## Arsitektur session dan role

Source web menggunakan cookie `appekraf_session`. Endpoint login mobile menghasilkan signed session token dengan mekanisme session backend yang sama. Flutter menyimpannya melalui secure storage lalu mengirimkannya sebagai cookie ke API web yang sudah ada.

Role tetap mengikuti backend:

```text
admin
pengguna
pengaju
```

Flutter tidak mengakses MySQL secara langsung. Query, hashing password, validasi form, approval, upload R2, kontrol role, dan status publik tetap diproses backend Next.js.

## Sebelum production

Ganti `API_BASE_URL`, konfigurasi Google OAuth Android/iOS, icon launcher, nama aplikasi jika diperlukan, serta signing key Android. Gunakan HTTPS dan matikan cleartext HTTP. Uji kembali `flutter analyze`, `flutter test`, build Android, dan build iOS pada mesin yang memiliki Flutter SDK/Xcode.

## Catatan validasi source ZIP

Source Flutter, import lokal, konfigurasi resource CRUD, konfigurasi form pengajuan, dan sintaks patch backend telah diperiksa secara statis saat paket dibuat. Lingkungan pembuat ZIP ini tidak menyediakan Flutter SDK, sehingga `flutter analyze` dan build APK tidak dapat dijalankan di sini. Project menyertakan script setup agar pemeriksaan final dapat langsung dijalankan setelah Flutter SDK tersedia di komputer Anda.
