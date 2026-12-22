import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/qris_view.dart';
import '../../app/services.dart';
import '../../app/widgets.dart';
import '../../core/format.dart';
import '../../data/card_controller.dart';
import '../../data/payment_orders.dart';
import '../login/login_screen.dart';
import '../vehicles/topup_screen.dart';
import 'card_lookup_screen.dart';

/// Menu pemilik kartu Park-On, sama dengan web pengguna. Hanya QR kendaraan dan akun yang perlu masuk.
class CardMenuScreen extends StatelessWidget {
  const CardMenuScreen({super.key, required this.onLoggedIn});

  final VoidCallback onLoggedIn;

  @override
  Widget build(BuildContext context) {
    final cards = Services.of(context).cards;
    void open(Widget page) => unawaited(Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page)));
    return Scaffold(
      appBar: AppBar(title: const Text('Kartu Park-On')),
      body: ListenableBuilder(
        listenable: cards,
        builder: (context, _) => PageBody(
          children: [
            if (cards.orders.isNotEmpty) PendingCardTopups(cards),
            ChoiceCard(
              icon: Icons.account_balance_wallet_outlined,
              title: 'Cek saldo',
              text: 'Pakai plat nomor dan nomor kartu.',
              onTap: () => open(const CardLookupScreen()),
            ),
            ChoiceCard(
              icon: Icons.add_circle_outline,
              title: 'Isi saldo',
              text: 'Tambah saldo parkir kendaraan Anda.',
              onTap: () => open(const CardLookupScreen(topup: true)),
            ),
            ChoiceCard(
              icon: Icons.qr_code_2,
              title: 'QR kendaraan dan akun',
              text: 'Masuk dengan nomor HP pemilik. Bisa parkir pakai QR di HP tanpa kartu.',
              onTap: () => open(LoginScreen(onLoggedIn: onLoggedIn)),
            ),
            const CheckoutNotice.balance(),
            const Note(
              'Belum punya kartu? Daftarkan kendaraan ke petugas parkir Park-On atau merchant terdaftar. '
              'Pendaftaran tidak bisa lewat app ini.',
            ),
          ],
        ),
      ),
    );
  }
}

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
              card: (plate: o.body['plate'] as String, suffix: o.body['card_suffix'] as String),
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
