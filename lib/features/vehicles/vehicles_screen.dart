import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/qris_view.dart';
import '../../app/services.dart';
import '../../app/widgets.dart';
import '../../core/api_exception.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import 'manage_screen.dart';
import 'topup_screen.dart';
import 'vehicle_qr_screen.dart';

/// Kendaraan milik nomor HP yang masuk. Yang sering dipakai (saldo, QR, isi saldo) tampil besar.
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
            if (me != null && me.vehicles.isEmpty) ...[
              StatusBanner(
                tone: Tone.info,
                title: 'Belum ada kendaraan dengan nomor ${formatPhone(me.phone)}',
                text: 'Daftarkan kendaraan di petugas parkir Park-On atau merchant terdaftar, dan minta nomor HP ini '
                    'dicatat sebagai pemilik. Setelah itu saldo dan QR kendaraan muncul di sini.',
              ),
              const Text('Mau parkir sekarang tanpa mendaftar? Beli karcis harian.'),
              OutlinedButton(onPressed: onBuyTicket, child: const Text('Beli karcis')),
            ],
            for (final v in me?.vehicles ?? const <OwnedVehicle>[]) _VehicleCard(v),
          ],
        );
      },
    );
  }

  static String _when(DateTime at, DateTime now) =>
      daysBetween(at, now) == 0 ? 'pukul ${clockTime(at)}' : '${shortDate(at)} pukul ${clockTime(at)}';
}

class _VehicleCard extends StatefulWidget {
  const _VehicleCard(this.vehicle);

  final OwnedVehicle vehicle;

  @override
  State<_VehicleCard> createState() => _VehicleCardState();
}

class _VehicleCardState extends State<_VehicleCard> {
  bool _creating = false;

  void _open(Widget page) => unawaited(Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page)));

  Future<void> _qr() async {
    final v = widget.vehicle;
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
    _open(VehicleQrScreen(vehicle: v));
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.vehicle;
    final text = Theme.of(context).textTheme;
    final muted = TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Flexible(child: PlateView(v.plate)),
                const SizedBox(width: 12),
                Text(v.type?.label ?? '', style: muted),
              ],
            ),
            const SizedBox(height: 16),
            Text('Saldo parkir', style: muted),
            Text(rupiah(v.balance), style: text.headlineMedium?.copyWith(fontSize: 36)),
            if (v.balance == 0)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: StatusBanner(tone: Tone.warning, title: 'Saldo habis. Isi saldo sebelum parkir.'),
              ),
            for (final o in Services.of(context).account.topupOrders)
              if (o.body['vehicle_id'] == v.id)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: PendingPaymentBanner(
                    title: 'Isi saldo belum selesai dibayar',
                    order: o,
                    onOpen: () => _open(TopupScreen.vehicle(Services.of(context).account, v, order: o)),
                  ),
                ),
            const SizedBox(height: 16),
            BusyButton(
              label: v.qrActive ? 'Tampilkan QR' : 'Buat QR',
              icon: Icons.qr_code_2,
              busy: _creating,
              onPressed: _qr,
            ),
            const SizedBox(height: 10),
            BusyButton(
              label: 'Isi saldo',
              icon: Icons.add,
              primary: false,
              onPressed: () => _open(TopupScreen.vehicle(Services.of(context).account, v)),
            ),
            TextButton(onPressed: () => _open(ManageScreen(vehicleId: v.id)), child: const Text('Kelola kartu dan QR')),
          ],
        ),
      ),
    );
  }
}
