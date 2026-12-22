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
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                ListenableBuilder(
                  listenable: services.account,
                  builder: (context, _) {
                    final me = services.account.account;
                    return Text(
                      'Email: ${me?.email ?? '-'}\nNomor HP: ${formatPhone(me?.phone ?? 'belum diisi')}',
                      style: const TextStyle(fontSize: 18),
                    );
                  },
                ),
                BusyButton(
                  label: 'Ubah nomor HP',
                  icon: Icons.edit_outlined,
                  primary: false,
                  onPressed: () =>
                      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const PhoneScreen())),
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
        const HelpView(),
      ],
    );
  }
}
