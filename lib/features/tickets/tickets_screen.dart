import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/qris_view.dart';
import '../../app/services.dart';
import '../../app/theme.dart';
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
        children: [
          Text('Karcis harian', style: text.headlineSmall),
          const Text(
            'Bayar sekali, berlaku seharian di lokasi Park-On dalam satu daerah. '
            'Cocok untuk kendaraan yang belum terdaftar.',
          ),
          FilledButton.icon(
            onPressed: () =>
                unawaited(Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const BuyTicketScreen()))),
            icon: const Icon(Icons.add),
            label: const Text('Beli karcis'),
          ),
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
