import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../app/widgets.dart';
import '../../core/format.dart';
import 'help_view.dart';
import 'phone_screen.dart';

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
    return PageBody(
      children: [
        Text('Akun', style: text.headlineSmall),
        ListenableBuilder(
          listenable: services.account,
          builder: (context, _) {
            final me = services.account.account;
            return Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.person_outline),
                    title: const Text('Email'),
                    subtitle: Text(me?.email ?? '-'),
                  ),
                  const Divider(indent: 16, endIndent: 16),
                  ListTile(
                    leading: const Icon(Icons.edit_outlined),
                    title: const Text('Nomor HP'),
                    subtitle: Text(formatPhone(me?.phone ?? 'belum diisi')),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () =>
                        Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const PhoneScreen())),
                  ),
                  const Divider(indent: 16, endIndent: 16),
                  ListTile(
                    leading: Icon(Icons.logout, color: Theme.of(context).colorScheme.error),
                    title: const Text('Keluar dari akun'),
                    onTap: () => _logout(context),
                  ),
                ],
              ),
            );
          },
        ),
        Text('Bantuan', style: text.titleMedium),
        const HelpView(),
      ],
    );
  }
}
