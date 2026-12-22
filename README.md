# Park-On: app pengguna

App Android dan iOS untuk pemilik kendaraan: cek saldo, isi saldo, QR kendaraan, dan karcis digital.
App untuk petugas parkir ada di repo lain.

## Yang sudah ada

- Beranda tanpa masuk, sama dengan web pengguna: "Saya pengunjung", "Saya punya kartu atau QR", dan "Masuk atau daftar akun".
- Cek saldo dan isi saldo tanpa masuk: tempel kartu (NFC), scan QR, atau pilih gambar QR. Cadangan: plat dan 4 karakter
  terakhir nomor kartu.
- Masuk atau daftar dengan email dan kode OTP; nomor HP hanya dicatat.
- Kendaraan: tambah sendiri, hubungkan kartu, isi saldo, QR kendaraan (tampilkan, bagikan, ganti, matikan), blokir kartu,
  undang orang lain memakai saldo yang sama.
- Karcis: beli untuk lokasi dan tanggal tertentu, simpan di HP, tampilkan QR tanpa sinyal.
- Akun dan bantuan.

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
| `CS_WHATSAPP` | Nomor WhatsApp CS, format `628xxxx`. Kosong = tombol chat tidak tampil. |

HTTP tanpa TLS hanya jalan di build debug.

## Cek dan build

- `flutter analyze` dan `flutter test`, otomatis di setiap pull request.
- APK debug: Actions > **Build APK** > Run workflow (manual). APK dikirim ke grup tester di Firebase App
  Distribution. Kalau secret Firebase belum lengkap atau `distribute` tidak dicentang, APK jadi artifact GitHub.
- iPhone: baca kartu butuh akun Apple Developer berbayar (kemampuan NFC Tag Reading, sudah ada di
  `ios/Runner/Runner.entitlements`) dan iPhone sungguhan.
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
