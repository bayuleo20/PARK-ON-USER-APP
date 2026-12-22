import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/services.dart';
import '../../app/widgets.dart';
import '../../core/format.dart';

/// Pertanyaan umum. Isinya mengikuti aturan produk di AGENTS.md; ubah bersama jika aturan berubah.
const _faq = [
  (
    'Kenapa wajib checkout (menunjukkan QR lagi) saat keluar?',
    'Supaya parkir Anda tercatat selesai. Tanpa checkout, pemilik kartu atau QR kendaraan ditagih lagi di lokasi '
        'parkir berikutnya, dan karcis tidak bisa dipakai di lokasi lain.',
  ),
  (
    'Kartu saya hilang.',
    'Buka tab Kendaraan, tekan Kelola kartu dan QR, lalu blokir kartu itu. Saldo tetap aman karena melekat ke plat, '
        'bukan ke kartu.',
  ),
  (
    'HP saya hilang.',
    'Masuk ke akun ini dari HP lain atau dari web Park-On, buka Kelola kartu dan QR, lalu tekan Matikan QR. '
        'Setelah itu buat QR baru.',
  ),
  (
    'Sinyal di lokasi parkir lemah.',
    'QR kendaraan dan karcis yang pernah dibuka di HP ini tetap tampil tanpa sinyal. Tunjukkan saja ke petugas.',
  ),
  (
    'Bisa daftar kendaraan atau kartu dari app?',
    'Belum. Pendaftaran dilakukan di petugas parkir Park-On atau merchant terdaftar. Minta nomor HP Anda dicatat '
        'sebagai pemilik supaya kendaraan muncul di app ini.',
  ),
  (
    'Saya salah mengetik plat di karcis.',
    'Karcis tidak bisa diubah atau diterbitkan ulang. Hubungi CS Park-On untuk dibantu.',
  ),
];

class AccountTab extends StatelessWidget {
  const AccountTab({super.key});

  Future<void> _logout(BuildContext context) async {
    final services = Services.of(context);
    final ok = await confirm(
      context,
      title: 'Keluar dari akun?',
      text: 'Saldo dan QR kendaraan dihapus dari HP ini dan bisa dibuka lagi setelah masuk. Karcis tetap tersimpan.',
      ok: 'Keluar',
    );
    if (ok) await services.auth.logout();
  }

  @override
  Widget build(BuildContext context) {
    final services = Services.of(context);
    final text = Theme.of(context).textTheme;
    final wa = services.config.whatsappLink('Halo CS Park-On, saya butuh bantuan.');
    return PageBody(
      children: [
        Text('Akun', style: text.headlineSmall),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                ListenableBuilder(
                  listenable: services.account,
                  builder: (context, _) => Text(
                    'Nomor HP: ${formatPhone(services.account.account?.phone ?? '-')}',
                    style: const TextStyle(fontSize: 18),
                  ),
                ),
                BusyButton(
                  label: 'Keluar dari akun',
                  icon: Icons.logout,
                  primary: false,
                  onPressed: () => _logout(context),
                ),
              ],
            ),
          ),
        ),
        Text('Bantuan', style: text.titleMedium),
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
      ],
    );
  }
}
