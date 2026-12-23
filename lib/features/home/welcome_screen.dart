import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../card/card_menu_screen.dart';
import '../help/help_view.dart';
import '../login/login_screen.dart';
import '../tickets/buy_ticket_screen.dart';
import '../tickets/tickets_screen.dart';

/// Beranda sebelum masuk, sama dengan web pengguna. Karcis, cek saldo, dan isi saldo tidak perlu akun.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, this.notice, required this.onLoggedIn});

  /// Alasan sesi sebelumnya berakhir.
  final String? notice;
  final VoidCallback onLoggedIn;

  @override
  Widget build(BuildContext context) {
    final Services(:tickets, :cards) = Services.of(context);
    final text = Theme.of(context).textTheme;
    void open(Widget page) => unawaited(Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page)));
    void login() => open(LoginScreen(onLoggedIn: onLoggedIn));

    return Scaffold(
      appBar: AppBar(title: const ParkOnLogo(onDark: true)),
      body: ListenableBuilder(
        listenable: Listenable.merge([tickets, cards]),
        builder: (context, _) => PageBody(
          children: [
            if (notice != null)
              StatusBanner(
                tone: Tone.info,
                title: notice!,
                action: TextButton(onPressed: login, child: const Text('Masuk lagi')),
              ),
            if (cards.orders.isNotEmpty) PendingCardTopups(cards),
            if (tickets.upcoming.isNotEmpty || tickets.orders.isNotEmpty) ...[
              Text('Karcis di HP ini', style: text.titleMedium),
              if (tickets.orders.isNotEmpty) PendingTickets(tickets.orders),
              for (final t in tickets.upcoming) TicketTile(t),
              const Divider(height: 16),
            ],
            Text('Mau parkir?', style: text.headlineSmall),
            const Text('Pilih yang sesuai dengan Anda.'),
            ChoiceCard(
              icon: Icons.confirmation_number_outlined,
              title: 'Saya pengunjung',
              text: 'Beli karcis harian untuk lokasi parkir Park-On. Bayar sekali, berlaku seharian.',
              primary: true,
              onTap: () => open(const BuyTicketScreen()),
            ),
            ChoiceCard(
              icon: Icons.credit_card,
              title: 'Saya punya kartu atau QR',
              text: 'Cek saldo dan isi saldo tanpa akun.',
              onTap: () => open(const CardMenuScreen()),
            ),
            ChoiceCard(
              icon: Icons.person_outline,
              title: 'Masuk atau daftar akun',
              text: 'Tambah kendaraan sendiri dan parkir pakai QR di HP, tanpa kartu.',
              onTap: login,
            ),
            TextButton(onPressed: () => open(const HelpScreen()), child: const Text('Bantuan')),
          ],
        ),
      ),
    );
  }
}
