import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../app/widgets.dart';
import '../../core/api_exception.dart';
import '../../core/format.dart';
import '../../data/models.dart';

/// Judul dan penjelasan status karcis untuk pengguna.
({Tone tone, String title, String? text}) describeTicket(TicketStatus t, DateTime now) {
  final date = longDate(t.useDate);
  if (t.state == 'void') return (tone: Tone.error, title: 'Karcis dibatalkan', text: 'Karcis ini tidak bisa dipakai.');
  if (t.state == 'forfeited') {
    return (
      tone: Tone.error,
      title: 'Karcis hangus',
      text: 'Sebelumnya QR tidak ditunjukkan lagi ke petugas saat keluar. Silakan beli karcis baru.',
    );
  }
  if (t.parkedLocationName != null) {
    return (
      tone: Tone.info,
      title: 'Sedang parkir di ${t.parkedLocationName}',
      text: 'Saat keluar, tunjukkan QR ini lagi ke petugas.',
    );
  }
  if (t.state == 'expired' || !now.isBefore(t.validUntil)) {
    return (tone: Tone.info, title: 'Karcis sudah berakhir', text: 'Berlaku $date.');
  }
  if (now.isBefore(t.validFrom)) {
    return (tone: Tone.info, title: 'Belum bisa dipakai', text: 'Karcis berlaku $date.');
  }
  return (
    tone: Tone.success,
    title: 'Karcis berlaku hari ini',
    text: 'Sampai pukul 23.59. Tunjukkan QR ini ke petugas saat masuk, dan sekali lagi saat keluar.',
  );
}

/// Karcis digital. QR digambar dari data di HP tanpa menunggu server, lalu statusnya diperbarui.
class TicketScreen extends StatefulWidget {
  const TicketScreen({super.key, required this.ticket});

  final SavedTicket ticket;

  @override
  State<TicketScreen> createState() => _TicketScreenState();
}

class _TicketScreenState extends State<TicketScreen> {
  late final AppLifecycleListener _lifecycle;
  TicketStatus? _status;
  ApiFailure? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(_load()));
    unawaited(_load());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final s = await Services.of(context).tickets.status(widget.ticket.qr);
      if (!mounted) return;
      setState(() {
        _status = s;
        _error = null;
      });
    } on ApiFailure catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.ticket;
    final error = _error;
    final rejected = error is ApiException && error.code == 'ticket_invalid';
    final status = rejected
        ? (tone: Tone.error, title: 'Karcis tidak dikenali', text: error.userMessage)
        : error != null
            ? (
                tone: Tone.warning,
                title: 'Status karcis belum bisa dicek',
                text: 'QR tetap bisa ditunjukkan ke petugas; petugas yang memeriksa karcis.',
              )
            : _status != null
                ? describeTicket(_status!, Services.of(context).clock())
                : (tone: Tone.info, title: 'Memeriksa status karcis…', text: null);
    return Scaffold(
      appBar: AppBar(title: const Text('Karcis')),
      body: PageBody(
        onRefresh: _load,
        children: [
          StatusBanner(tone: status.tone, title: status.title, text: status.text),
          if (!rejected) QrPanel(t.qr, label: 'QR karcis ${t.plate}'),
          Center(child: PlateView(t.plate)),
          Text(
            [?t.type?.label, longDate(t.useDate)].join(' · '),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          if (t.areaName != null) Text('Berlaku di lokasi Park-On ${t.areaName}', textAlign: TextAlign.center),
          if (status.tone != Tone.error) const CheckoutNotice.ticket(),
          BusyButton(label: 'Perbarui status', icon: Icons.refresh, primary: false, busy: _loading, onPressed: _load),
          const Note(
            'Jangan bagikan QR ini. Karcis hanya berlaku untuk plat di atas dan tidak bisa diterbitkan ulang. '
            'Karcis tersimpan di HP ini saja dan hilang jika app dihapus.',
            center: true,
          ),
        ],
      ),
    );
  }
}
