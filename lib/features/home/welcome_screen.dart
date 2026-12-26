import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/qris_card.dart';
import '../../app/services.dart';
import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../core/format.dart';
import '../card/card_lookup_screen.dart';
import '../card/pending_card_topups.dart';
import '../help/help_view.dart';
import '../locations/locations_screen.dart';
import '../login/login_screen.dart';
import '../tickets/buy_ticket_screen.dart';
import '../tickets/tickets_screen.dart';
import '../vehicles/join_screens.dart';

/// Beranda sebelum masuk, sama dengan web pengguna. Karcis, cek saldo, dan isi saldo tidak perlu akun.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, this.notice, required this.onLoggedIn});

  /// Alasan sesi sebelumnya berakhir.
  final String? notice;
  final VoidCallback onLoggedIn;

  @override
  Widget build(BuildContext context) {
    final Services(:tickets, :cards) = Services.of(context);
    final ThemeData(textTheme: text, colorScheme: scheme) = Theme.of(context);
    void open(Widget page) => unawaited(Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page)));
    void login() => open(LoginScreen(onLoggedIn: onLoggedIn));

    return Scaffold(
      appBar: AppBar(title: const ParkOnLogo(onDark: true)),
      body: ListenableBuilder(
        listenable: Listenable.merge([tickets, cards]),
        builder: (context, _) {
          final now = Services.of(context).clock();
          final today = [for (final t in tickets.upcoming) if (daysBetween(t.useDate, now) == 0) t];
          return PageBody(
            hero: today.isEmpty ? BuyTicketHero(title: 'Mau parkir?', onTap: () => open(const BuyTicketScreen())) : null,
            children: [
              if (notice != null)
                StatusBanner(
                  tone: Tone.info,
                  title: notice!,
                  action: TextButton(onPressed: login, child: const Text('Masuk lagi')),
                ),
              if (cards.orders.isNotEmpty) PendingCardTopups(cards),
              if (tickets.upcoming.isNotEmpty || tickets.orders.isNotEmpty) ...[
                if (tickets.orders.isNotEmpty) PendingTickets(tickets.orders),
                for (final t in today) TodayTicketCard(t),
                for (final t in tickets.upcoming)
                  if (!today.contains(t)) TicketTile(t),
              ],
              if (today.isNotEmpty)
                BusyButton(
                  label: 'Beli karcis lagi',
                  icon: Icons.add,
                  primary: false,
                  onPressed: () => open(const BuyTicketScreen()),
                ),
              Text('Punya kartu atau QR kendaraan?', style: text.titleMedium),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    Expanded(
                      child: _Tile(
                        title: 'Cek saldo',
                        mark: Icon(Icons.account_balance_wallet_outlined, size: 32, color: scheme.primary),
                        onTap: () => open(const CardLookupScreen()),
                      ),
                    ),
                    Expanded(
                      child: _Tile(
                        title: 'Isi saldo',
                        mark: const QrisMark(),
                        onTap: () => open(const CardLookupScreen(topup: true)),
                      ),
                    ),
                  ],
                ),
              ),
              ChoiceCard(
                icon: Icons.person_outline,
                title: 'Masuk atau daftar',
                text: 'Parkir pakai QR di HP, tanpa kartu.',
                onTap: login,
              ),
              ChoiceCard(
                icon: Icons.group_add_outlined,
                title: 'Gabung saldo bersama',
                text: 'Punya kode undangan dari keluarga atau teman?',
                onTap: () => open(JoinScreen(onLoggedIn: onLoggedIn)),
              ),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    Expanded(
                      child: _Tile(
                        title: 'Lokasi parkir',
                        mark: Icon(Icons.place_outlined, size: 32, color: scheme.primary),
                        onTap: () => open(const LocationsScreen()),
                      ),
                    ),
                    Expanded(
                      child: _Tile(
                        title: 'Bantuan dan CS',
                        mark: Icon(Icons.chat_outlined, size: 32, color: scheme.primary),
                        onTap: () => open(const HelpScreen()),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Pilihan kecil berdampingan.
class _Tile extends StatelessWidget {
  const _Tile({required this.title, required this.mark, required this.onTap});

  final String title;
  final Widget mark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: Card(
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 14,
                children: [
                  SizedBox(height: 32, child: Align(alignment: Alignment.centerLeft, widthFactor: 1, child: mark)),
                  Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ),
        ),
      );
}
