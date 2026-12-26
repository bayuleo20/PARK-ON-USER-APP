# Panduan untuk AI agent dan engineer

Berlaku untuk semua AI coding agent dan anggota tim.
Bahasa dokumentasi, komentar kode, dan teks UI: Indonesia. Nama identifier kode: Inggris.

## Konteks

- App Android dan iOS untuk pemilik kendaraan (bukan jukir). Versi web dengan fungsi serupa: `bayuleo20/park-on-user-web`.
- Rancangan dan keputusan produk: repo knowledge `bayuleo20/PARK-ON`,
  `knowledge/70-project-claude/brief-web-dan-app-pengguna.md`.
- Backend: `bayuleo20/PARK-ON-BACKEND`. **`api/openapi.yaml` di sana adalah sumber kebenaran.**
  Butuh perubahan API? Ubah spec di repo backend dulu.
- Hanya buat layar untuk data yang endpoint-nya sudah ada. Jangan membuat layar dengan data palsu.
- **Repo ini publik.** Jangan menulis alamat server internal, kredensial, nomor CS, atau data pengguna.

## Aturan produk (Bayu, 2026-12-21)

- Saldo melekat ke **kendaraan + pemakainya** (akun atau kartu), bukan ke plat saja (Bayu, 2026-12-22). Satu plat bisa
  punya beberapa saldo terpisah. Saldo dipakai bersama hanya lewat undangan; setiap anggota punya QR sendiri.
- Tanpa akun: cek dan isi saldo dengan menempelkan kartu (NFC), scan QR, atau gambar QR. Plat + 4 karakter terakhir nomor
  kartu hanya cadangan dan tidak ditampilkan di depan.
- Dengan akun (email + OTP, nomor HP hanya dicatat): tambah kendaraan sendiri, hubungkan kartu, parkir pakai QR.
  QR boleh dicetak sendiri. Satu kartu hanya terhubung ke satu akun. Penggabungan saldo selalu minta persetujuan.
- Kartu RFID baru hanya dari petugas atau merchant.
- Karcis sekali beli **tidak punya saldo dan tidak bisa diisi**. Plat di karcis tidak bisa diubah setelah dibayar.
- Petugas tidak menerima tunai. Jangan menulis teks yang menyuruh membayar tunai ke petugas.
- Isi saldo dan karcis dibayar dengan QRIS Midtrans atau dummy, mengikuti backend. App harus jalan dengan keduanya.
  Lunas atau tidaknya hanya ditentukan server. Catatan "Uji coba" dihapus saat Park-On menerima uang sungguhan.
- Slide pengenalan (Bayu, 2026-12-24) tampil sekali untuk pengguna baru dan menonjolkan untungnya mendaftar, terutama bayar sekali untuk
  banyak lokasi seharian. Syaratnya wajib tertulis: daerah dan pengelola sama, keluar dicatat petugas. Karcis juga berlaku begitu,
  jadi jangan ditulis khusus untuk yang mendaftar.
- Beranda sebelum masuk (Bayu, 2026-12-24): gambar parkir dengan tombol "Beli karcis", lalu "Cek saldo", "Isi saldo", "Masuk atau daftar",
  dan "Gabung saldo bersama" (kode undangan dulu, lalu masuk, lalu bergabung otomatis). Karcis, cek saldo, dan isi saldo bisa tanpa masuk.
  Di bawahnya "Lokasi parkir" dan "Bantuan dan CS". Pengguna yang sudah masuk langsung ke tab Kendaraan.
- Kontak CS memakai nomor contoh (`AppConfig.dummyCsWhatsapp`) sampai secret `CS_WHATSAPP` diisi (Bayu, 2026-12-24).
  Nomor asli tidak ditulis di repo.
- Lokasi parkir dari `GET /v1/public/locations`. Belum ada alamat di backend; titik peta hanya untuk lokasi yang koordinatnya diisi admin.
- OTP lewat email. Selama backend memakai penyedia dummy, kodenya tampil di layar.

## Kode

- `lib/core`: koneksi API, sesi, penyimpanan aman. `lib/data`: model dan controller. `lib/features`: layar.
- `lib/device`: NFC (`MainActivity.kt`, `AppDelegate.swift`), kamera, galeri, dan menu bagikan. Layar memakainya lewat
  `Services`, supaya bisa diuji tanpa perangkat.
- Flutter 3.50 memisahkan Material: impor `package:material_ui/material_ui.dart`, bukan `flutter/material.dart`.
- Error API: `{"code","message","request_id"}`. Tampilkan `message`; pakai `code` untuk logika.
- Refresh token **sekali pakai**, jadi refresh hanya lewat `AuthService` (diserialkan). Jangan menambah jalur lain.
- Permintaan yang memotong uang memakai kunci idempoten dari `PendingKeys`. Kunci dipakai ulang sampai server
  memberi jawaban pasti, supaya sinyal putus tidak membuat bayar dobel.
- Pembelian yang belum dibayar disimpan di `PaymentOrders` sebelum QRIS tampil. Hasilnya diambil dengan mengirim
  ulang permintaan yang sama (kunci idempoten sama) setelah server menyatakan lunas.
- Uang: rupiah integer, jangan float.
- Token, isi QR, dan karcis hanya disimpan di `SecureStore`. Jangan dicatat di log.
- QR kendaraan dan karcis harus bisa dibuka **tanpa sinyal**. Karcis tetap ada setelah keluar akun,
  karena karcis hilang tidak diterbitkan ulang.
- HTTP tanpa TLS hanya di build debug (`android/app/src/debug`).

## Tampilan untuk semua kalangan (Bayu, 2026-12-21)

- Huruf minimal 16 px, catatan minimal 14 px, tombol dan isian minimal 48 px.
- Satu pertanyaan per layar untuk alur panjang. Pilihan berupa tombol besar.
- Plat ditampilkan seperti plat asli dan dikonfirmasi sebelum bayar.
- Isian plat (permintaan Bayu 2026-12-24) memakai `PlateController` dan `plateInputFormatters`: keyboard huruf besar, isi tanpa
  spasi (N1234AB), jarak N 1234 AB hanya digambar. Jangan menyisipkan spasi saat mengetik atau memakai
  `enableSuggestions: false` di kolom plat; alasannya ada di kode. Tap di luar kolom menutup keyboard di semua layar
  (`DismissKeyboardOnTapOutside`).
- Bahasa awam dan sapaan "Anda". "QR plat" ditulis "QR kendaraan". Peringatan wajib checkout memakai `CheckoutNotice`.
- Aksi yang jarang dan berisiko (ganti/matikan QR, blokir kartu) dan keluar dari saldo ada di layar "Kelola".
- Anggota saldo bersama (Bayu, 2026-12-24) diatur dari kartu kendaraan, bukan dari Kelola. Undangan berupa kode yang dikirim
  sebagai teks; jangan dibuat QR, supaya tidak tertukar dengan QR kendaraan dan QRIS. Setelah bergabung, anggota langsung
  diarahkan membuat QR kendaraan sendiri.
- Warna dan font dari `lib/app/theme.dart`. Jangan menulis kode warna brand di layar. Cek mode terang dan gelap.

## Status parkir dan jenis QR (Bayu, 2026-12-24)

- Istilah dan warna sama dengan app jukir: hijau = "Berhasil masuk" dan "Sedang parkir", biru = "Berhasil keluar" dan
  "Sudah keluar". Tulis masuk/keluar, bukan tap in/tap out.
- Selama layar QR terbuka, `ParkingPoller` mengecek server tiap 5 detik. Hasil penuh layar (`ParkingResultPage`) hanya
  muncul untuk perubahan setelah jawaban pertama (`ParkingWatch`). Data dari `last_session` di API.
- Tiga bentuk QR yang tidak boleh disamakan: QRIS memakai `QrisCard` (tampilan standar ASPI, tanpa logo Park-On di
  dalamnya; nama merchant dan NMID dibaca dari isi QRIS), karcis memakai `TicketCard`, kendaraan `VehicleQrCard`.
- Semua yang berurusan dengan parkir (karcis, QR kendaraan, saldo, beli karcis) memakai gambar parkir `ParkingScene`. Layar
  QRIS tidak. Tombol yang berujung membayar memakai logo `QrisMark`; ikon `qr_code_2` hanya untuk QR parkir. Tulis
  "QR karcis" atau "QR kendaraan", jangan "QR" saja (Bayu, 2026-12-24).
- Layar QR harus ringan di HP lama. QR hanya lewat `QrImage` (dihitung sekali per isi; jangan `QrImageView`), dan karcis
  tanpa clip bentuk bebas atau bayangan kabur. Unduh dan Bagikan gambar memakai
  `ImageActionBar`: dua tombol berdampingan di bawah layar (Bayu, 2026-12-24).

## Shorebird

- Patch dikirim lewat workflow Kirim patch, hanya untuk perubahan kode Dart (lihat README). Jangan memakai
  `--allow-native-diffs` atau `--allow-build-flag-diffs`; kalau Shorebird menolak, buat rilis baru.
- Naikkan `appUpdate` (`lib/core/app_update.dart`) di setiap patch. Ikon Material baru mengubah aset font, jadi
  butuh rilis baru.
- `FLUTTER_VERSION` di `build-apk.yml` dan `patch.yml` harus sama. Naik versi Flutter = rilis baru.
- Patch bisa masuk ke HP yang datanya dibuat versi lama. Aturan migrasi data tetap berlaku.

## Perintah

```
flutter analyze
flutter test
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080
```

Build APK di GitHub Actions hanya manual. Pull request hanya menjalankan analyze dan test.
