# Park-On: app pengguna

App Android dan iOS untuk pemilik kendaraan: cek saldo, isi saldo, QR kendaraan, dan karcis digital.
App untuk petugas parkir ada di repo lain.

## Yang sudah ada

- Slide pengenalan (untungnya mendaftar) sekali saja, saat app pertama kali dibuka.
- Beranda tanpa masuk: "Beli karcis", "Cek saldo", "Isi saldo", dan "Masuk atau daftar".
- Cek saldo dan isi saldo tanpa masuk: tempel kartu (NFC), scan QR, atau pilih gambar QR. Cadangan: plat dan 4 karakter
  terakhir nomor kartu.
- Masuk atau daftar dengan email dan kode OTP; nomor HP hanya dicatat.
- Kendaraan: tambah sendiri, hubungkan kartu, isi saldo, QR kendaraan (tampilkan, bagikan, ganti, matikan), blokir kartu,
  undang orang lain memakai saldo yang sama.
- Karcis: beli untuk lokasi dan tanggal tertentu, simpan di HP, tampilkan QR tanpa sinyal.
- Lokasi parkir: daftar per daerah, cari, dan buka titiknya di Google Maps.
- Akun, kontak CS lewat WhatsApp, dan bantuan.

Isi saldo dan karcis dibayar dengan QRIS Midtrans atau simulasi, mengikuti backend. Kode OTP dikirim lewat email bila backend sudah diatur; selain itu simulasi. Riwayat parkir, notifikasi, komplain, dan tunggakan
belum ada karena endpoint-nya belum ada di backend.

## Menjalankan

Butuh Flutter 3.50.4 dan backend Park-On yang sedang berjalan.

```
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080
```

| Dart define | Arti |
|---|---|
| `API_BASE_URL` | Alamat backend. Default `http://10.0.2.2:8080` (dari emulator Android ke laptop). |
| `CS_WHATSAPP` | Nomor WhatsApp CS, format `628xxxx`. Kosong = nomor contoh yang belum aktif. |

HTTP tanpa TLS hanya jalan di build debug.

## Cek dan build

- `flutter analyze` dan `flutter test`, otomatis di setiap pull request.
- APK debug: Actions > **Build APK** > Run workflow (manual). APK dikirim ke grup tester di Firebase App
  Distribution. Kalau secret Firebase belum lengkap atau `distribute` tidak dicentang, APK jadi artifact GitHub.
- iPhone: baca kartu butuh akun Apple Developer berbayar (kemampuan NFC Tag Reading, sudah ada di
  `ios/Runner/Runner.entitlements`) dan iPhone sungguhan.
- Build release masih memakai kunci debug. Siapkan kunci rilis sebelum masuk Play Store.

### Patch tanpa pasang ulang (Shorebird)

[Shorebird](https://docs.shorebird.dev) mengirim perbaikan kode Dart langsung ke HP. App jukir dan app
pengguna terdaftar sebagai dua app terpisah, jadi patch dari repo ini hanya masuk ke app ini.

Persiapan sekali:

1. Buat akun di [console.shorebird.dev](https://console.shorebird.dev), lalu buat API key. Peran App Manager
   dibutuhkan untuk langkah 2; setelah itu boleh diganti kunci berperan Developer.
2. Simpan kuncinya sebagai secret `SHOREBIRD_TOKEN`, lalu jalankan **Build APK** dengan `mode` = `daftar-shorebird`.
3. Simpan `app_id` dari ringkasan run ke `shorebird.yaml`, dan tambahkan `shorebird.yaml` ke `flutter: assets:`
   di `pubspec.yaml`.

Rilis dan patch:

1. **Build APK** dengan `mode` = `shorebird`. APK ini build release, jadi alamat backend wajib `https://`.
   Catat versi rilisnya (mis. `0.1.0+80`) dari ringkasan run. HP harus memasang APK ini sekali.
2. Perbaiki bug, lalu jalankan **Kirim patch** dengan versi rilis itu. Bawaannya `uji_saja`; hapus centangnya
   untuk benar-benar mengirim. Alamat backend harus sama dengan saat merilis.
3. HP mengunduh patch saat app dibuka, dan patch aktif setelah app **ditutup lalu dibuka lagi**.

Aturan:

- Patch membawa semua kode Dart di branch yang dipilih. Kalau `main` sudah berisi fitur yang belum boleh
  dirilis, buat branch `hotfix/...` dari commit rilisnya dan kirim patch dari sana.
- Perubahan native, plugin, aset, ikon, atau versi Flutter butuh APK baru. Shorebird menolak patch seperti itu.
- Satu patch untuk satu versi rilis. APK dari mode `debug` tidak bisa menerima patch.
- Paket gratis: 5.000 pemasangan patch per bulan, gabungan kedua app.

### Server uji lewat internet

Server uji di laptop kantor bisa dibuka lewat Cloudflare Tunnel tanpa IP publik. Aturan WAF Cloudflare memblokir
permintaan tanpa header `X-Parkon-Access` yang cocok dengan secret `SERVER_ACCESS_KEY`. App mengirim header itu hanya
lewat HTTPS. Kunci di dalam APK bisa dibongkar, jadi ini pengaman masa uji, bukan untuk produksi. Mengganti kunci
berarti membuat rilis Shorebird baru, karena patch harus memakai nilai yang sama dengan rilisnya.

### Secret GitHub

| Secret | Isi |
|---|---|
| `API_BASE_URL` | Alamat backend yang ditanam di APK |
| `DEBUG_KEYSTORE_BASE64` | Kunci tanda tangan APK uji. Harus tetap sama supaya update bisa dipasang di atas app lama |
| `FIREBASE_APP_ID` | App ID Android di Firebase (package `id.parkon.user`) |
| `FIREBASE_WIF_PROVIDER` | Workload Identity Provider khusus repo ini |
| `FIREBASE_SERVICE_ACCOUNT_EMAIL` | Service account dengan role Firebase App Distribution Admin |
| `SERVER_ACCESS_KEY` (opsional) | Kunci akses server uji di Cloudflare |
| `SHOREBIRD_TOKEN` | API key Shorebird untuk rilis dan patch |
| `CS_WHATSAPP` (opsional) | Nomor WhatsApp CS. Kosong = nomor contoh |

Grup tester bawaan `internal`, bisa diganti lewat variable `FIREBASE_TESTER_GROUPS`.

Aturan pengembangan ada di [AGENTS.md](AGENTS.md).
