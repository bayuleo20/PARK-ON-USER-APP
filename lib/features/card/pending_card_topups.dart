import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/qris_view.dart';
import '../../core/format.dart';
import '../../data/card_controller.dart';
import '../../data/payment_orders.dart';
import '../vehicles/topup_screen.dart';

/// Isi saldo tanpa akun yang belum selesai dibayar.
class PendingCardTopups extends StatelessWidget {
  const PendingCardTopups(this.cards, {super.key});

  final CardController cards;

  @override
  Widget build(BuildContext context) {
    void open(PaymentOrder o) => unawaited(Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => TopupScreen.card(
              cards,
              card: CardProof.of(o),
              plate: formatPlate(o.plateNo),
              order: o,
            ),
          ),
        ));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        for (final o in cards.orders)
          PendingPaymentBanner(title: 'Isi saldo belum selesai dibayar', order: o, onOpen: () => open(o)),
      ],
    );
  }
}
