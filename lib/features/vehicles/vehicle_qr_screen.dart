import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/parking_result.dart';
import '../../app/parking_status.dart';
import '../../app/services.dart';
import '../../app/widgets.dart';
import '../../core/api_exception.dart';
import '../../data/models.dart';
import '../../data/parking_watch.dart';

/// QR kendaraan (di API: QR plat), pengganti kartu. QR yang tersimpan di HP langsung digambar tanpa
/// menunggu server, lalu dicocokkan dengan server. Selama layar terbuka, status parkir dipantau supaya
/// pengguna langsung melihat "Berhasil masuk" atau "Berhasil keluar" setelah petugas mencatatnya.
class VehicleQrScreen extends StatefulWidget {
  const VehicleQrScreen({super.key, required this.wallet});

  final Wallet wallet;

  @override
  State<VehicleQrScreen> createState() => _VehicleQrScreenState();
}

class _VehicleQrScreenState extends State<VehicleQrScreen> {
  late String? _qr = Services.of(context).account.cachedQr(widget.wallet.id);
  bool _inactive = false;
  ApiFailure? _error;
  final _watch = ParkingWatch();
  late final ParkingPoller _poller;
  ParkingEvent? _event;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    _poller = ParkingPoller(_checkParking);
  }

  @override
  void dispose() {
    _poller.dispose();
    super.dispose();
  }

  Wallet get _wallet => Services.of(context).account.account?.wallet(widget.wallet.id) ?? widget.wallet;

  Future<void> _checkParking() async {
    final account = Services.of(context).account;
    await account.refresh();
    if (!mounted || account.error != null) return;
    final event = _watch.update(_wallet.session);
    setState(() => _event = event ?? _event);
  }

  Future<void> _load() async {
    try {
      final qr = await Services.of(context).account.fetchQr(widget.wallet.id);
      if (!mounted) return;
      setState(() {
        _qr = qr;
        _inactive = qr == null;
        _error = null;
      });
    } on ApiFailure catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _share(String qr) async {
    try {
      await Services.of(context).qrTools.shareQr(qr: qr, plate: widget.wallet.plate);
    } on ApiFailure catch (e) {
      if (mounted) showMessage(context, e.userMessage);
    }
  }

  void _retry() {
    setState(() => _error = null);
    unawaited(_load());
  }

  @override
  Widget build(BuildContext context) {
    final qr = _qr;
    final error = _error;
    final wallet = _wallet;
    final session = wallet.session;
    final event = _event;
    if (event != null && session != null) {
      return ParkingResultPage(
        key: ValueKey(event),
        event: event,
        session: session,
        plate: wallet.plate,
        type: wallet.type,
        balance: wallet.balance,
        onShowQr: () => setState(() => _event = null),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('QR kendaraan')),
      body: PageBody(
        children: [
          if (_inactive)
            const StatusBanner(
              tone: Tone.error,
              title: 'QR ini sudah dimatikan',
              text: 'Kembali ke daftar kendaraan, lalu buat QR baru.',
            )
          else if (qr != null) ...[
            if (session != null && session.isActive) ParkingPanel(session),
            VehicleQrPanel(qr, label: 'QR kendaraan ${widget.wallet.plate}'),
            Center(child: PlateView(widget.wallet.plate)),
            if (error != null)
              const StatusBanner(
                tone: Tone.info,
                title: 'Sinyal sedang lemah',
                text: 'QR tetap bisa ditunjukkan ke petugas.',
              ),
            BusyButton(
              label: 'Simpan atau bagikan QR',
              icon: Icons.ios_share,
              primary: false,
              onPressed: () => _share(qr),
            ),
            const CheckoutNotice.balance(),
            const Note(
              'Gambar QR boleh dicetak dan dibawa. Siapa pun yang memegangnya bisa parkir dengan saldo ini, '
              'jadi berikan hanya ke orang yang Anda percaya.',
              center: true,
            ),
          ] else if (error != null)
            LoadError(error: error, onRetry: _retry)
          else
            const Padding(padding: EdgeInsets.all(64), child: Center(child: CircularProgressIndicator())),
        ],
      ),
    );
  }
}
