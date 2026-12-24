import 'package:material_ui/material_ui.dart';

import '../../app/open_link.dart';
import '../../app/services.dart';
import '../../app/widgets.dart';
import '../../core/format.dart';

/// Nomor WhatsApp CS dan tombol chat.
class CsContactCard extends StatelessWidget {
  const CsContactCard({super.key});

  @override
  Widget build(BuildContext context) {
    final config = Services.of(context).config;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Text('CS Park-On', style: Theme.of(context).textTheme.titleLarge),
            const Text('Ada kendala karcis, saldo, atau petugas tidak ada di lokasi? Kirim pesan ke CS.'),
            SelectableText(
              formatPhone('+${config.csWhatsapp}'),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            if (config.isDummyCs) const Note('Nomor contoh, belum aktif.'),
            BusyButton(
              label: 'Chat lewat WhatsApp',
              icon: Icons.chat_outlined,
              onPressed: () => openLink(
                context,
                config.whatsappLink('Halo CS Park-On, saya butuh bantuan.'),
                failure: 'WhatsApp tidak bisa dibuka di HP ini.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
