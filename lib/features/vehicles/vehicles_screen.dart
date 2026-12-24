import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/parking_status.dart';
import '../../app/parking_scene.dart';
import '../../app/qris_card.dart';
import '../../app/qris_view.dart';
import '../../app/services.dart';
import '../../app/theme.dart';
import '../../app/ticket_card.dart';
import '../../app/widgets.dart';
import '../../core/api_exception.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import 'add_screens.dart';
import 'manage_screen.dart';
import 'members_screen.dart';
import 'topup_screen.dart';
import 'vehicle_qr_screen.dart';

/// Kendaraan di akun yang masuk. Yang sering dipakai (saldo, QR, isi saldo) tampil besar.
class VehiclesTab extends StatelessWidget {
  const VehiclesTab({super.key, required this.onBuyTicket});

  final VoidCallback onBuyTicket;

  @override
  Widget build(BuildContext context) {
    final account = Services.of(context).account;
    return ListenableBuilder(
      listenable: account,
      builder: (context, _) {
        final me = account.account;
        final error = account.error;
        return PageBody(
          onRefresh: account.refresh,
          children: [
            Text('Kendaraan saya', style: Theme.of(context).textTheme.headlineSmall),
            if (error != null && me == null) LoadError(error: error, onRetry: account.refresh),
            if (error != null && me != null)
              StatusBanner(
                tone: Tone.warning,
                title: 'Saldo belum bisa diperbarui',
                text: '${error.userMessage} Yang tampil adalah data ${_when(account.updatedAt!, Services.of(context).clock())}.',
                action: TextButton.icon(
                  onPressed: account.loading ? null : account.refresh,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Coba lagi'),
                ),
              ),
            if (me == null && error == null)
              const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator())),
            for (final w in me?.wallets ?? const <Wallet>[]) _WalletCard(w),
            if (me != null && me.wallets.isEmpty) ...[
              const Text('Belum ada kendaraan. Pilih cara menambahkannya.'),
              const AddChoices(),
              const Text('Hanya parkir sekali? Beli karcis harian.'),
              OutlinedButton(onPressed: onBuyTicket, child: const Text('Beli karcis')),
            ],
            if (me != null && me.wallets.isNotEmpty)
              BusyButton(
                label: 'Tambah kendaraan atau kartu',
                icon: Icons.add,
                primary: false,
                onPressed: () =>
                    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const AddScreen())),
              ),
          ],
        );
      },
    );
  }

  static String _when(DateTime at, DateTime now) =>
      daysBetween(at, now) == 0 ? 'pukul ${clockTime(at)}' : '${shortDate(at)} pukul ${clockTime(at)}';
}

class _WalletCard extends StatefulWidget {
  const _WalletCard(this.wallet);

  final Wallet wallet;

  @override
  State<_WalletCard> createState() => _WalletCardState();
}

class _WalletCardState extends State<_WalletCard> {
  bool _creating = false;

  void _open(Widget page) => unawaited(Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page)));

  Future<void> _qr() async {
    final v = widget.wallet;
    if (!v.qrActive) {
      setState(() => _creating = true);
      try {
        await Services.of(context).account.createQr(v.id);
      } on ApiFailure catch (e) {
        if (mounted) showMessage(context, e.userMessage);
        return;
      } finally {
        if (mounted) setState(() => _creating = false);
      }
      if (!mounted) return;
    }
    _open(VehicleQrScreen(wallet: v));
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.wallet;
    final text = Theme.of(context).textTheme;
    final orders = [for (final o in Services.of(context).account.topupOrders) if (o.body['wallet_id'] == v.id) o];
    final hasNotice = !v.active ||
        v.balance == 0 ||
        orders.isNotEmpty ||
        ParkingPanel.isRelevant(v.session, Services.of(context).clock());
    return PerforatedCard(
      color: Theme.of(context).colorScheme.surface,
      line: context.tones.outline,
      top: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ParkingScene(
            radius: PerforatedCard.radius,
            vehicle: vehicleIcon(v.type),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 96, 30),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    v.members.length > 1 ? 'Saldo bersama (${v.members.length} orang)' : 'Saldo parkir',
                    style: const TextStyle(color: ParkOnColors.brandLight, fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      rupiah(v.balance),
                      style: text.headlineMedium?.copyWith(fontSize: 36, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
            child: Center(child: PlateView(v.plate)),
          ),
        ],
      ),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (ParkingPanel.isRelevant(v.session, Services.of(context).clock())) ParkingPanel(v.session!),
            if (!v.active)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: StatusBanner(tone: Tone.error, title: 'Kendaraan ini dinonaktifkan. Hubungi CS Park-On.'),
              )
            else if (v.balance == 0)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: StatusBanner(tone: Tone.warning, title: 'Saldo kosong. Isi saldo sebelum parkir.'),
              ),
            for (final o in orders)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: PendingPaymentBanner(
                    title: 'Isi saldo belum selesai dibayar',
                    order: o,
                    onOpen: () => _open(TopupScreen.vehicle(Services.of(context).account, v, order: o)),
                  ),
                ),
            if (hasNotice) const SizedBox(height: 16),
            BusyButton(
              label: !v.qrActive
                  ? 'Buat QR kendaraan'
                  : v.session?.isActive ?? false
                      ? 'QR kendaraan untuk keluar'
                      : 'Tampilkan QR kendaraan',
              icon: Icons.qr_code_2,
              busy: _creating,
              onPressed: _qr,
            ),
            const SizedBox(height: 10),
            BusyButton(
              label: 'Isi saldo',
              trailing: const QrisMark(),
              primary: false,
              onPressed: () => _open(TopupScreen.vehicle(Services.of(context).account, v)),
            ),
            const SizedBox(height: 8),
            MembersRow(v),
            TextButton(onPressed: () => _open(ManageScreen(walletId: v.id)), child: const Text('Kelola')),
          ],
        ),
      ),
    );
  }
}
