# Park-On: app pengguna

App Android dan iOS untuk pemilik kendaraan: cek saldo, isi saldo, QR kendaraan, dan karcis digital.
App untuk petugas parkir ada di repo lain.

## Yang sudah ada

- Masuk dengan nomor HP dan kode OTP.
- Kendaraan: saldo per plat, tampilkan/ganti/matikan QR kendaraan, isi saldo, blokir kartu hilang.
- Karcis: beli untuk lokasi dan tanggal tertentu, simpan di HP, tampilkan QR tanpa sinyal.
- Akun dan bantuan.

Pembayaran dan OTP masih simulasi, mengikuti backend. Riwayat parkir, notifikasi, komplain, dan tunggakan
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
- APK debug: Actions > **Build APK** > Run workflow (manual). Alamat backend dari secret `API_BASE_URL`
  atau input. Secret opsional: `CS_WHATSAPP`, `DEBUG_KEYSTORE_BASE64`.
- Build release masih memakai kunci debug. Siapkan kunci rilis sebelum masuk Play Store.

Aturan pengembangan ada di [AGENTS.md](AGENTS.md).
