/// Konfigurasi build, diisi lewat `--dart-define`. Repo ini publik: jangan menulis alamat server
/// internal atau nomor CS asli di sini.
///
/// - `API_BASE_URL`: alamat backend. Default `http://10.0.2.2:8080` (emulator Android ke backend di laptop).
/// - `CS_WHATSAPP`: nomor WhatsApp CS, format 628xxxx. Kosong = [dummyCsWhatsapp].
/// - `ACCESS_KEY`: kunci akses server uji yang dibuka lewat Cloudflare Tunnel (README). Boleh kosong.
class AppConfig {
  const AppConfig({required this.apiBaseUrl, this.accessKey = '', this.csWhatsapp = dummyCsWhatsapp});

  /// Nomor contoh selama nomor CS asli belum ada (Bayu, 2026-12-24). Bukan nomor siapa pun.
  static const dummyCsWhatsapp = '6280000000000';

  final Uri apiBaseUrl;
  final String accessKey;
  final String csWhatsapp;

  factory AppConfig.fromEnvironment() => AppConfig(
        apiBaseUrl: Uri.parse(const String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:8080')),
        accessKey: const String.fromEnvironment('ACCESS_KEY'),
        csWhatsapp: parseCsWhatsapp(const String.fromEnvironment('CS_WHATSAPP')),
      );

  /// Workflow mengirim teks kosong kalau secret-nya belum diisi, jadi kosong juga berarti nomor contoh.
  static String parseCsWhatsapp(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    return digits.isEmpty ? dummyCsWhatsapp : digits;
  }

  bool get isDummyCs => csWhatsapp == dummyCsWhatsapp;

  /// Tautan wa.me dengan pesan awal.
  Uri whatsappLink(String text) => Uri.https('wa.me', '/$csWhatsapp', {'text': text});
}
