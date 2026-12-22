import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../help/help_view.dart';
import '../login/login_screen.dart';
import '../tickets/buy_ticket_screen.dart';
import '../tickets/tickets_screen.dart';

/// Beranda sebelum masuk. Karcis bisa dibeli tanpa akun; nomor HP baru diminta di "Sudah terdaftar".
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, this.notice, required this.onLoggedIn});

  /// Alasan sesi sebelumnya berakhir.
  final String? notice;
  final VoidCallback onLoggedIn;

  @override
  Widget build(BuildContext context) {
    final tickets = Services.of(context).tickets;
    final text = Theme.of(context).textTheme;
    void open(Widget page) => unawaited(Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page)));
    void login() => open(LoginScreen(onLoggedIn: onLoggedIn));

    return Scaffold(
      appBar: AppBar(title: const ParkOnLogo(onDark: true)),
      body: ListenableBuilder(
        listenable: tickets,
        builder: (context, _) => PageBody(
          children: [
            if (notice != null)
              StatusBanner(
                tone: Tone.info,
                title: notice!,
                action: TextButton(onPressed: login, child: const Text('Masuk lagi')),
              ),
            if (tickets.upcoming.isNotEmpty || tickets.orders.isNotEmpty) ...[
              Text('Karcis di HP ini', style: text.titleMedium),
              if (tickets.orders.isNotEmpty) PendingTickets(tickets.orders),
              for (final t in tickets.upcoming) TicketTile(t),
              const Divider(height: 16),
            ],
            Text('Mau parkir?', style: text.headlineSmall),
            const Text('Apakah kendaraan Anda sudah terdaftar di Park-On?'),
            _Choice(
              icon: Icons.confirmation_number_outlined,
              title: 'Belum terdaftar',
              text: 'Beli karcis harian. Bayar sekali, berlaku seharian.',
              primary: true,
              onTap: () => open(const BuyTicketScreen()),
            ),
            _Choice(
              icon: Icons.two_wheeler,
              title: 'Sudah terdaftar',
              text: 'Cek saldo, isi saldo, atau tampilkan QR. Masuk dengan nomor HP.',
              onTap: login,
            ),
            TextButton(onPressed: () => open(const HelpScreen()), child: const Text('Bantuan')),
          ],
        ),
      ),
    );
  }
}

/// Pilihan besar di beranda, sama dengan beranda web pengguna.
class _Choice extends StatelessWidget {
  const _Choice({required this.icon, required this.title, required this.text, required this.onTap, this.primary = false});

  final IconData icon;
  final String title;
  final String text;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = primary ? Colors.white : scheme.onSurface;
    final accent = primary ? Colors.white : scheme.primary;
    return Semantics(
      button: true,
      child: Card(
        color: primary ? ParkOnColors.brand : null,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              spacing: 16,
              children: [
                Icon(icon, size: 40, color: accent),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(title, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: fg)),
                      Text(text, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: fg)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: accent),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
