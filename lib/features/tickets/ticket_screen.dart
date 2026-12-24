import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/parking_result.dart';
import '../../app/parking_status.dart';
import '../../app/services.dart';
import '../../app/theme.dart';
import '../../app/ticket_card.dart';
import '../../app/widgets.dart';
import '../../core/api_exception.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/parking_watch.dart';
import '../../device/qr_tools.dart';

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
      tone: Tone.success,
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

/// Karcis digital. QR digambar dari data di HP tanpa menunggu server, lalu statusnya dipantau selama
/// layar terbuka supaya pengguna langsung melihat hasil saat petugas mencatat masuk atau keluar.
class TicketScreen extends StatefulWidget {
  const TicketScreen({super.key, required this.ticket});

  final SavedTicket ticket;

  @override
  State<TicketScreen> createState() => _TicketScreenState();
}

class _TicketScreenState extends State<TicketScreen> {
  late final ParkingPoller _poller;
  final _watch = ParkingWatch();
  ParkingEvent? _event;
  DateTime? _checkedAt;
  TicketStatus? _status;
  ApiFailure? _error;
  bool _loading = false;
  final _card = GlobalKey();
  bool _sharing = false;

  @override
  void initState() {
    super.initState();
    _poller = ParkingPoller(_check);
  }

  @override
  void dispose() {
    _poller.dispose();
    super.dispose();
  }

  /// Diminta pengguna: tombolnya menampilkan putaran.
  Future<void> _load() async {
    if (_loading) return;
    setState(() => _loading = true);
    await _check();
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _check() async {
    final services = Services.of(context);
    try {
      final s = await services.tickets.status(widget.ticket.qr);
      if (!mounted) return;
      final event = _watch.update(s.session);
      setState(() {
        _status = s;
        _checkedAt = services.clock();
        _error = null;
        _event = event ?? _event;
      });
    } on ApiFailure catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  /// Gambar karcis yang dibagikan sama persis dengan yang tampil di layar.
  Future<void> _share() async {
    if (_sharing) return;
    final tools = Services.of(context).qrTools;
    setState(() => _sharing = true);
    try {
      final png = await captureImage(
        _card.currentContext!.findRenderObject()! as RenderRepaintBoundary,
        background: ParkOnColors.brandLight,
      );
      await tools.shareImage(png: png, name: 'Karcis Park-On ${widget.ticket.plate}');
    } on ApiFailure catch (e) {
      if (mounted) showMessage(context, e.userMessage);
    } on Exception {
      if (mounted) showMessage(context, 'Gambar karcis tidak bisa dibuat. Coba lagi.');
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.ticket;
    final error = _error;
    final rejected = error is ApiException && error.code == 'ticket_invalid';
    final status = rejected
        ? (tone: Tone.error, title: 'Karcis tidak dikenali', text: error.userMessage)
        : error != null && _status == null
            ? (
                tone: Tone.warning,
                title: 'Status karcis belum bisa dicek',
                text: 'QR tetap bisa ditunjukkan ke petugas; petugas yang memeriksa karcis.',
              )
            : _status != null
                ? describeTicket(_status!, Services.of(context).clock())
                : (tone: Tone.info, title: 'Memeriksa status karcis…', text: null);
    final session = rejected ? null : _status?.session;
    final event = _event;
    final now = Services.of(context).clock();
    if (event != null && session != null) {
      return ParkingResultPage(
        key: ValueKey(event),
        event: event,
        session: session,
        plate: t.plate,
        type: t.type,
        onShowQr: () => setState(() => _event = null),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Karcis')),
      body: PageBody(
        onRefresh: _load,
        children: [
          if (ParkingPanel.isRelevant(session, now)) ParkingPanel(session!, showCharge: false),
          if (session == null || !session.isActive)
            StatusBanner(tone: status.tone, title: status.title, text: status.text),
          if (error != null && !rejected && _checkedAt != null)
            Note('Sinyal sedang lemah. Status ini diperiksa pukul ${clockTime(_checkedAt!)}.', center: true),
          if (rejected)
            Center(child: PlateView(t.plate))
          else
            RepaintBoundary(
              key: _card,
              child: TicketCard(
                qr: t.qr,
                plate: t.plate,
                type: t.type,
                date: longDate(t.useDate),
                areaName: t.areaName,
              ),
            ),
          if (status.tone != Tone.error)
            BusyButton(
              label: 'Simpan atau bagikan karcis',
              icon: Icons.ios_share,
              busy: _sharing,
              onPressed: _share,
            ),
          if (status.tone != Tone.error) const CheckoutNotice.ticket(),
          BusyButton(label: 'Perbarui status', icon: Icons.refresh, primary: false, busy: _loading, onPressed: _load),
          const Note(
            'Karcis hanya berlaku untuk plat di atas dan tidak bisa diterbitkan ulang. Simpan gambarnya sebagai '
            'cadangan, karena karcis di app hilang jika app dihapus. Bagikan hanya ke orang yang membawa kendaraan ini.',
            center: true,
          ),
        ],
      ),
    );
  }
}
