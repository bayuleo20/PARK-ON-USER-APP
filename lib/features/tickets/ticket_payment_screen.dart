import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/qris_view.dart';
import '../../app/services.dart';
import '../../app/widgets.dart';
import '../../core/format.dart';
import '../../data/payment_orders.dart';
import 'ticket_screen.dart';

/// Bayar karcis dengan QRIS. Setelah lunas, layar ini diganti karcisnya.
class TicketPaymentScreen extends StatelessWidget {
  const TicketPaymentScreen({super.key, required this.order});

  final PaymentOrder order;

  @override
  Widget build(BuildContext context) {
    final tickets = Services.of(context).tickets;
    return Scaffold(
      appBar: AppBar(title: const Text('Bayar karcis')),
      body: PageBody(
        children: [
          Center(child: PlateView(formatPlate(order.plateNo))),
          QrisView(
            payment: order.payment,
            afterPaid: 'Setelah lunas, layar ini berganti menjadi QR karcis parkir untuk ditunjukkan ke petugas.',
            onPaid: () async {
              final t = await tickets.finish(order);
              if (!context.mounted) return;
              unawaited(
                Navigator.pushReplacement(context, MaterialPageRoute<void>(builder: (_) => TicketScreen(ticket: t))),
              );
            },
            onClosed: () async {
              await tickets.discard(order);
              if (context.mounted) Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }
}
