import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/qris_view.dart';
import '../../app/parking_scene.dart';
import '../../app/services.dart';
import '../../app/theme.dart';
import '../../app/ticket_card.dart';
import '../../app/widgets.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/payment_orders.dart';
import 'buy_ticket_screen.dart';
import 'ticket_payment_screen.dart';
import 'ticket_screen.dart';

/// Karcis harian yang dibeli di HP ini.
class TicketsTab extends StatelessWidget {
  const TicketsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final tickets = Services.of(context).tickets;
    final text = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: tickets,
      builder: (context, _) => PageBody(
        hero: BuyTicketHero(
          title: 'Karcis harian',
          onTap: () =>
              unawaited(Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const BuyTicketScreen()))),
        ),
        children: [
          if (tickets.orders.isNotEmpty) PendingTickets(tickets.orders),
          if (tickets.upcoming.isNotEmpty) Text('Bisa dipakai', style: text.titleMedium),
          for (final t in tickets.upcoming) TicketTile(t),
          if (tickets.past.isNotEmpty) Text('Sudah lewat', style: text.titleMedium),
          for (final t in tickets.past) TicketTile(t),
        ],
      ),
    );
  }
}

/// Ajakan utama untuk pengunjung, bergambar seperti karcisnya.
class BuyTicketHero extends StatelessWidget {
  const BuyTicketHero({super.key, required this.title, required this.onTap});

  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ParkingScene(
        vehicle: Icons.two_wheeler,
        vehicleSize: 92,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: Colors.white, fontSize: 32),
              ),
              const SizedBox(height: 4),
              const Text(
                'Beli karcis sekali,\nberlaku seharian.',
                style: TextStyle(color: Colors.white, fontSize: 16, height: 1.4),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: ParkOnColors.accent,
                  foregroundColor: ParkOnColors.ink,
                  minimumSize: const Size(0, 56),
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                ),
                onPressed: onTap,
                icon: const Icon(Icons.confirmation_number_outlined),
                label: const Text('Beli karcis'),
              ),
            ],
          ),
        ),
      );
}

/// Karcis yang menunggu dibayar. Tampil juga di layar masuk, karena karcis tidak terikat akun.
class PendingTickets extends StatelessWidget {
  const PendingTickets(this.orders, {super.key});

  final List<PaymentOrder> orders;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          for (final o in orders)
            PendingPaymentBanner(
              title: 'Pembayaran karcis belum selesai',
              order: o,
              onOpen: () => unawaited(
                Navigator.push(context, MaterialPageRoute<void>(builder: (_) => TicketPaymentScreen(order: o))),
              ),
            ),
        ],
      );
}

/// Karcis yang berlaku hari ini, dengan tombol QR yang langsung terlihat karena dipakai di lokasi parkir.
class TodayTicketCard extends StatelessWidget {
  const TodayTicketCard(this.ticket, {super.key});

  final SavedTicket ticket;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final session = Services.of(context).tickets.knownStatus(ticket)?.session;
    final parked = session != null && session.isActive;
    return PerforatedCard(
      color: scheme.surface,
      line: context.tones.outline,
      top: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ParkingHeader(
            title: 'Karcis parkir',
            subtitle: [?ticket.type?.label, 'Hari ini'].join(' · '),
            type: ticket.type,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Column(
              spacing: 10,
              children: [
                PlateView(ticket.plate),
                Text(
                  parked ? 'Sedang parkir di ${session.locationName}' : ticket.areaName ?? 'Berlaku sampai 23.59',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: parked ? FontWeight.w700 : null,
                    color: parked ? context.tones.success : scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: BusyButton(
          label: parked ? 'QR karcis untuk keluar' : 'Tampilkan QR karcis',
          icon: Icons.qr_code_2,
          onPressed: () => unawaited(
            Navigator.push(context, MaterialPageRoute<void>(builder: (_) => TicketScreen(ticket: ticket))),
          ),
        ),
      ),
    );
  }
}

class TicketTile extends StatelessWidget {
  const TicketTile(this.ticket, {super.key});

  final SavedTicket ticket;

  @override
  Widget build(BuildContext context) {
    final session = Services.of(context).tickets.knownStatus(ticket)?.session;
    return Card(
      child: ListTile(
        minTileHeight: 72,
        leading: const Icon(Icons.confirmation_number_outlined, size: 36),
        title: Text(ticket.plate, style: Theme.of(context).textTheme.titleLarge),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              [dayLabel(ticket.useDate, Services.of(context).clock()), ?ticket.areaName].join(' · '),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            if (session != null && session.isActive)
              Text(
                'Sedang parkir di ${session.locationName}',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: context.tones.success),
              ),
          ],
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => unawaited(
          Navigator.push(context, MaterialPageRoute<void>(builder: (_) => TicketScreen(ticket: ticket))),
        ),
      ),
    );
  }
}
