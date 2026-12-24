import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/services.dart';
import '../../app/widgets.dart';
import '../../core/app_update.dart';

/// Pertanyaan umum. Isinya mengikuti aturan produk di AGENTS.md; ubah bersama jika aturan berubah.
const _faq = [
  (
    'Kenapa wajib checkout (menunjukkan QR lagi) saat keluar?',
    'Supaya parkir Anda tercatat selesai. Tanpa checkout, pemilik kartu atau QR kendaraan ditagih lagi di lokasi '
        'parkir berikutnya, dan karcis tidak bisa dipakai di lokasi lain.',
  ),
  (
    'Kartu saya hilang.',
    'Jika kartu sudah terhubung ke akun, buka tab Kendaraan, tekan Kelola, lalu blokir kartu itu. Saldo tetap aman '
        'di akun. Jika belum terhubung, hubungi CS Park-On.',
  ),
  (
    'HP saya hilang.',
    'Masuk ke akun ini dari HP lain atau dari web Park-On, buka Kelola, lalu tekan Matikan QR. '
        'Setelah itu buat QR baru.',
  ),
  (
    'Apa bedanya QRIS dan QR parkir?',
    'QRIS berlogo QRIS dan dipakai untuk membayar lewat aplikasi bank atau e-wallet. QR karcis (bergambar karcis) '
        'dan QR kendaraan (berkepala biru) untuk ditunjukkan ke petugas saat masuk dan keluar. Keduanya tidak bisa ditukar.',
  ),
  (
    'Bagaimana saya tahu sudah tercatat masuk atau keluar?',
    'Biarkan layar QR terbuka. Setelah petugas mencatat, layar berganti hijau "Berhasil masuk" atau biru '
        '"Berhasil keluar". Selama parkir, kendaraan atau karcis Anda bertanda "Sedang parkir".',
  ),
  (
    'Sinyal di lokasi parkir lemah.',
    'QR kendaraan dan karcis yang pernah dibuka di HP ini tetap tampil tanpa sinyal. Tunjukkan saja ke petugas.',
  ),
  (
    'Bagaimana cara parkir tanpa kartu?',
    'Buat akun dengan email, tambah kendaraan, lalu isi saldo. Di lokasi parkir, tunjukkan QR kendaraan dari app '
        'atau QR yang Anda cetak sendiri.',
  ),
  (
    'Saya sudah punya kartu. Bisa masuk ke app?',
    'Bisa. Di tab Kendaraan pilih Hubungkan kartu, lalu tempelkan kartu ke HP. Saldo kartu langsung muncul di akun.',
  ),
  (
    'Satu kendaraan dipakai beberapa orang. Bagaimana saldonya?',
    'Setiap akun punya saldo sendiri untuk plat yang sama. Kalau mau memakai satu saldo bersama, buka Kelola lalu '
        'undang orang itu. Masing-masing punya QR sendiri.',
  ),
  (
    'Saya salah mengetik plat di karcis.',
    'Karcis tidak bisa diubah atau diterbitkan ulang. Hubungi CS Park-On untuk dibantu.',
  ),
];

/// Bantuan untuk pengguna yang belum masuk.
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Bantuan')),
        body: const PageBody(children: [HelpView()]),
      );
}

/// Kontak CS dan pertanyaan umum. Dipakai di tab Akun dan [HelpScreen].
class HelpView extends StatelessWidget {
  const HelpView({super.key});

  @override
  Widget build(BuildContext context) {
    final wa = Services.of(context).config.whatsappLink('Halo CS Park-On, saya butuh bantuan.');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        if (wa != null)
          BusyButton(
            label: 'Chat CS lewat WhatsApp',
            icon: Icons.chat_outlined,
            onPressed: () async {
              final opened = await launchUrl(wa, mode: LaunchMode.externalApplication).catchError((_) => false);
              if (!opened && context.mounted) showMessage(context, 'WhatsApp tidak bisa dibuka di HP ini.');
            },
          )
        else
          const Text('Ada kendala? Sementara ini, tanyakan langsung ke petugas parkir Park-On di lokasi.'),
        Card(
          child: Column(
            children: [
              for (final (q, a) in _faq)
                ExpansionTile(
                  title: Text(q, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  shape: const Border(),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [Text(a)],
                ),
            ],
          ),
        ),
        const Text('Pembaruan app: $appUpdate', textAlign: TextAlign.center),
      ],
    );
  }
}
