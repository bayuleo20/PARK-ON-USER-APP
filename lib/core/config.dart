/// Konfigurasi build, diisi lewat `--dart-define`. Repo ini publik: jangan menulis alamat server
/// internal atau nomor CS di sini.
///
/// - `API_BASE_URL`: alamat backend. Default `http://10.0.2.2:8080` (emulator Android ke backend di laptop).
/// - `CS_WHATSAPP`: nomor WhatsApp CS, format 628xxxx. Kosong = tombol chat tidak tampil.
/// - `ACCESS_KEY`: kunci akses server uji yang dibuka lewat Cloudflare Tunnel (README). Boleh kosong.
class AppConfig {
  const AppConfig({required this.apiBaseUrl, this.accessKey = '', this.csWhatsapp = ''});

  final Uri apiBaseUrl;
  final String accessKey;
  final String csWhatsapp;

  factory AppConfig.fromEnvironment() => AppConfig(
        apiBaseUrl: Uri.parse(const String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:8080')),
        accessKey: const String.fromEnvironment('ACCESS_KEY'),
        csWhatsapp: const String.fromEnvironment('CS_WHATSAPP').replaceAll(RegExp(r'\D'), ''),
      );

  /// Tautan wa.me dengan pesan awal, atau null jika nomor CS belum diatur.
  Uri? whatsappLink(String text) =>
      csWhatsapp.isEmpty ? null : Uri.https('wa.me', '/$csWhatsapp', {'text': text});
}
