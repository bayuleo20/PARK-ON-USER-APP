# Park-On: app pengguna

App Android dan iOS untuk pemilik kendaraan: cek saldo, isi saldo, QR kendaraan, dan karcis digital.
App untuk petugas parkir ada di repo lain.

## Yang sudah ada

- Masuk dengan nomor HP dan kode OTP.
- Kendaraan: saldo per plat, tampilkan/ganti/matikan QR kendaraan, isi saldo, blokir kartu hilang.
- Karcis: beli untuk lokasi dan tanggal tertentu, simpan di HP, tampilkan QR tanpa sinyal.
- Akun dan bantuan.

Isi saldo dan karcis dibayar dengan QRIS Midtrans atau simulasi, mengikuti backend. OTP masih simulasi. Riwayat parkir, notifikasi, komplain, dan tunggakan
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
| `CS_WHATSAPP` | Nomor WhatsApp CS, format `628xxxx`. Kosong = tombol chat tidak tampil. |

HTTP tanpa TLS hanya jalan di build debug (Android). Di iPhone hal ini tidak diblokir otomatis, jadi build yang
dibagikan ke pengguna wajib memakai alamat HTTPS.

### Mencoba di iPhone (Apple ID gratis)

Butuh Mac dengan Xcode dan iPhone yang tersambung kabel. App uji kedaluwarsa setelah 7 hari, lalu dipasang ulang.

1. Xcode > Settings > Accounts: masuk dengan Apple ID.
2. Salin `ios/Flutter/Local.xcconfig.example` menjadi `ios/Flutter/Local.xcconfig`, isi bundle ID dan Team ID.
3. iPhone: aktifkan Developer Mode (Pengaturan > Privasi & Keamanan).
4. `flutter run --release --dart-define=API_BASE_URL=<alamat backend>`. Pakai `--release`, karena build debug
   tidak bisa dibuka lagi dari layar utama iPhone.
5. iPhone: percayai sertifikat di Pengaturan > Umum > VPN & Manajemen Perangkat, lalu izinkan akses jaringan lokal
   saat app memintanya.

## Cek dan build

- `flutter analyze` dan `flutter test`, otomatis di setiap pull request.
- APK debug: Actions > **Build APK** > Run workflow (manual). APK dikirim ke grup tester di Firebase App
  Distribution. Kalau secret Firebase belum lengkap atau `distribute` tidak dicentang, APK jadi artifact GitHub.
- Build release masih memakai kunci debug. Siapkan kunci rilis sebelum masuk Play Store.

| Secret | Isi |
|---|---|
| `API_BASE_URL` | Alamat backend yang ditanam di APK |
| `DEBUG_KEYSTORE_BASE64` | Kunci tanda tangan APK uji. Harus tetap sama supaya update bisa dipasang di atas app lama |
| `FIREBASE_APP_ID` | App ID Android di Firebase (package `id.parkon.user`) |
| `FIREBASE_WIF_PROVIDER` | Workload Identity Provider khusus repo ini |
| `FIREBASE_SERVICE_ACCOUNT_EMAIL` | Service account dengan role Firebase App Distribution Admin |
| `CS_WHATSAPP` (opsional) | Nomor WhatsApp CS |

Grup tester bawaan `internal`, bisa diganti lewat variable `FIREBASE_TESTER_GROUPS`.

Aturan pengembangan ada di [AGENTS.md](AGENTS.md).
