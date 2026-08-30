# SI PARIK BANGKA Mobile
## Firebase Realtime Database Direct + Cloudflare R2

Source Flutter ini memakai arsitektur:

```text
Flutter
├─ Firebase Realtime Database -> data aplikasi langsung
├─ Firebase Auth custom/anonymous -> identitas teknis untuk Security Rules
└─ Next.js SI PARIK -> verifikasi akun `pengguna`, upload/delete Cloudflare R2
```

`APP_BASE_URL` tidak digunakan. Konfigurasi server aman memakai `SI_PARIK_WEB_URL` dari file `.env` di root project. Paket ini sudah diisi dengan URL produksi:

```env
SI_PARIK_WEB_URL=https://dinas-pariwisata-kabupaten-bangka-w.vercel.app
```

Jika ingin memakai Next.js lokal pada Android Emulator, cukup ubah `.env` menjadi:

```env
SI_PARIK_WEB_URL=http://10.0.2.2:3000
```

Lalu jalankan `flutter run` seperti biasa.

## Fitur Deteksi terbaru

- Input nama pelapor, foto kamera/galeri, GPS, lokasi database, dan catatan.
- Lokasi terdekat otomatis dipilih dari wisata/kuliner/hotel/satwa endemik dan masih dapat diganti manual.
- Model menyimpan **seluruh objek hasil deteksi** sesudah confidence threshold dan NMS, bukan hanya prediksi dengan confidence tertinggi.
- Firebase menyimpan:
  - `detections`: seluruh objek (label, confidence, class index, bounding box)
  - `deteksi_jenis`: rekap setiap jenis (count, max confidence, average confidence)
  - `deteksi_utama`: tetap disimpan untuk kompatibilitas data lama
  - `jumlah_objek`
- Foto yang diunggah ke Cloudflare R2 adalah **foto hasil deteksi yang sudah diberi bounding box + label + confidence**, bukan foto mentah input pengguna.
- Record menyimpan `image_url`, `image_key`, dan `image_kind = hasil_deteksi`.

## Akun Petugas

- Pengajuan Ekraf/SDM/Komunitas dapat dihapus permanen.
- Delete pengajuan memanggil server Next.js sehingga file pengajuan di Cloudflare R2 dan record Firebase terhapus bersama.
- Halaman Monitoring Deteksi menampilkan statistik, grafik 7 hari, lokasi terbanyak, pelapor, semua jenis sampah, foto hasil deteksi, detail, dan delete.
- Delete laporan deteksi menghapus foto R2 dan record Firebase.

## Konfigurasi Firebase Android

Gunakan `google-services.json` dari project Firebase SI PARIK yang sama dengan web pada:

```text
android/app/google-services.json
```

Aktifkan Anonymous Authentication karena halaman publik/deteksi menggunakan UID teknis guest. Login Petugas/Admin tetap diverifikasi dari node `pengguna` melalui server SI PARIK dan memperoleh Firebase custom token untuk Rules.

Deploy rules dari:

```text
firebase/database.rules.json
```

## Menjalankan

```bash
flutter clean
flutter pub get
flutter run
```

Build release:

```bash
flutter build apk --release
```

URL yang digunakan mengikuti isi file `.env`, jadi tidak perlu `--dart-define`.

## Catatan keamanan

Jangan memasukkan `CLOUDFLARE_ACCESS_KEY_ID`, `CLOUDFLARE_SECRET_ACCESS_KEY`, Firebase service-account private key, atau secret server lain ke source Flutter/APK. Semua operasi yang membutuhkan secret R2 dilakukan oleh Next.js.


## Konfigurasi `.env`

File `.env` sudah disertakan. Jika domain berubah, edit `SI_PARIK_WEB_URL` lalu jalankan `flutter clean`, `flutter pub get`, dan `flutter run`. Jangan menyimpan secret Cloudflare R2 atau Firebase Admin di `.env` Flutter.
