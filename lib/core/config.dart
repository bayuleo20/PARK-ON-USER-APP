/// Konfigurasi build, diisi lewat `--dart-define`. Repo ini publik: jangan menulis alamat server
/// internal atau nomor CS di sini.
///
/// - `API_BASE_URL`: alamat backend. Default `http://10.0.2.2:8080` (emulator Android ke backend di laptop).
/// - `CS_WHATSAPP`: nomor WhatsApp CS, format 628xxxx. Kosong = tombol chat tidak tampil.
class AppConfig {
  const AppConfig({required this.apiBaseUrl, this.csWhatsapp = ''});

  final Uri apiBaseUrl;
  final String csWhatsapp;

  factory AppConfig.fromEnvironment() => AppConfig(
        apiBaseUrl: Uri.parse(const String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:8080')),
        csWhatsapp: const String.fromEnvironment('CS_WHATSAPP').replaceAll(RegExp(r'\D'), ''),
      );

  /// Tautan wa.me dengan pesan awal, atau null jika nomor CS belum diatur.
  Uri? whatsappLink(String text) =>
      csWhatsapp.isEmpty ? null : Uri.https('wa.me', '/$csWhatsapp', {'text': text});
}
