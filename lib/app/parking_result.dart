import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../data/models.dart';
import '../data/parking_watch.dart';
import 'parking_scene.dart';
import 'services.dart';
import 'theme.dart';
import 'ticket_card.dart';
import 'widgets.dart';

/// Satu layar penuh begitu petugas mencatat masuk (hijau) atau keluar (biru). HP bergetar supaya hasilnya
/// terasa walaupun layarnya sedang menghadap petugas.
class ParkingResultPage extends StatefulWidget {
  const ParkingResultPage({
    super.key,
    required this.event,
    required this.session,
    required this.plate,
    this.type,
    this.balance,
    required this.onShowQr,
  });

  final ParkingEvent event;
  final ParkingSession session;
  final String plate;
  final VehicleType? type;

  /// Sisa saldo. Null untuk karcis.
  final int? balance;
  final VoidCallback onShowQr;

  @override
  State<ParkingResultPage> createState() => _ParkingResultPageState();
}

class _ParkingResultPageState extends State<ParkingResultPage> with SingleTickerProviderStateMixin {
  late final _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
  bool _started = false;

  bool get _entered => widget.event == ParkingEvent.entered;

  @override
  void initState() {
    super.initState();
    unawaited(HapticFeedback.heavyImpact());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    MediaQuery.disableAnimationsOf(context) ? _anim.value = 1 : unawaited(_anim.forward());
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = _entered
        ? const [Color(0xFF23935A), ParkOnColors.success, Color(0xFF0D4D29)]
        : const [Color(0xFF2B6FCB), ParkOnColors.brand, ParkOnColors.brandDark];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: colors[1],
        body: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors),
          ),
          child: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [_hero(context), const SizedBox(height: 24), _rise(_receipt(context))],
                        ),
                      ),
                    ),
                  ),
                ),
                _buttons(colors.last),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _hero(BuildContext context) => Semantics(
        liveRegion: true,
        child: Column(
          children: [
            AnimatedBuilder(
              animation: _anim,
              builder: (context, _) => CustomPaint(size: const Size(168, 132), painter: _CheckPainter(_anim.value, _ink)),
            ),
            const SizedBox(height: 12),
            Text(
              _entered ? 'Berhasil masuk' : 'Berhasil keluar',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: Colors.white, fontSize: 32, height: 1.2),
            ),
            const SizedBox(height: 4),
            Text(
              _entered ? 'Selamat parkir di ${widget.session.locationName}' : 'Terima kasih, hati-hati di jalan',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 16, height: 1.35),
            ),
          ],
        ),
      );

  Color get _ink => _entered ? ParkOnColors.success : ParkOnColors.brand;

  Widget _rise(Widget child) {
    final t = CurvedAnimation(parent: _anim, curve: const Interval(.3, .75, curve: Curves.easeOutCubic));
    return FadeTransition(
      opacity: t,
      child: SlideTransition(position: Tween(begin: const Offset(0, .12), end: Offset.zero).animate(t), child: child),
    );
  }

  Widget _receipt(BuildContext context) {
    final s = widget.session;
    final scheme = Theme.of(context).colorScheme;
    final balance = widget.balance;
    final rows = [
      if (!_entered) ('Lokasi', s.locationName),
      if (balance != null) ...[
        if (_entered) ('Saldo dipotong', rupiah(s.charged)),
        if (s.refunded > 0) ('Saldo dikembalikan', rupiah(s.refunded)),
        ('Sisa saldo', rupiah(balance)),
      ],
    ];
    return PerforatedCard(
      color: scheme.surface,
      line: context.tones.outline,
      top: Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
        child: Column(
          spacing: 18,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 12,
              children: [
                Icon(vehicleIcon(widget.type), size: 36, color: scheme.onSurfaceVariant),
                Flexible(child: PlateView(widget.plate)),
              ],
            ),
            _entered ? _time(context, 'Jam masuk', s.startedAt, large: true) : _trip(context, s),
          ],
        ),
      ),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            for (final (label, value) in rows)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  Expanded(child: Text(label, style: TextStyle(fontSize: 16, color: scheme.onSurfaceVariant))),
                  Expanded(
                    child: Text(
                      value,
                      textAlign: TextAlign.end,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            if (_entered)
              const Text(
                'Saat keluar, tunjukkan QR ini lagi ke petugas.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.35),
              ),
          ],
        ),
      ),
    );
  }

  Widget _time(BuildContext context, String label, DateTime at, {bool large = false}) {
    final today = daysBetween(at, Services.of(context).clock()) == 0;
    return Column(
      children: [
        Text(label, style: TextStyle(fontSize: 14, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        Text(
          clockTime(at),
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontSize: large ? 44 : 30, height: 1.2),
        ),
        if (!today) Text(shortDate(at), style: const TextStyle(fontSize: 14)),
      ],
    );
  }

  /// Jam masuk dan keluar, dengan lama parkir di antaranya.
  Widget _trip(BuildContext context, ParkingSession s) => Column(
        spacing: 10,
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 20,
            children: [
              _time(context, 'Masuk', s.startedAt),
              Icon(Icons.chevron_right, size: 32, color: Theme.of(context).colorScheme.onSurfaceVariant),
              _time(context, 'Keluar', s.endedAt!),
            ],
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Text(
                'Parkir ${durationText(s.endedAt!.difference(s.startedAt))}',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                ),
              ),
            ),
          ),
        ],
      );

  Widget _buttons(Color ink) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 4,
            children: [
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: ink),
                onPressed: () => Navigator.pop(context),
                child: const Text('Selesai'),
              ),
              TextButton(
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                onPressed: widget.onShowQr,
                child: const Text('Tampilkan QR lagi'),
              ),
            ],
          ),
        ),
      );
}

/// Lingkaran putih yang membesar, centang yang tergambar, riak, dan taburan kecil di sekelilingnya.
class _CheckPainter extends CustomPainter {
  const _CheckPainter(this.t, this.ink);

  final double t;
  final Color ink;

  static double _part(double t, double begin, double end, Curve curve) => Interval(begin, end, curve: curve).transform(t);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    const r = 42.0;
    final pop = _part(t, 0, .4, Curves.easeOutBack);
    final spread = _part(t, .15, .7, Curves.easeOutCubic);
    canvas
      ..drawCircle(c, r + 22 * spread, Paint()..color = Colors.white.withValues(alpha: .10))
      ..drawCircle(c, r + 11 * spread, Paint()..color = Colors.white.withValues(alpha: .16));
    const bits = 10;
    for (var i = 0; i < bits; i++) {
      final angle = i * 2 * math.pi / bits + .3;
      final p = c + Offset(math.cos(angle) * 1.18, math.sin(angle) * .92) * (r + 24 * spread);
      final paint = Paint()
        ..color = (i.isEven ? ParkOnColors.accent : Colors.white).withValues(alpha: spread);
      if (i % 3 == 0) {
        canvas
          ..save()
          ..translate(p.dx, p.dy)
          ..rotate(angle)
          ..drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-5, -2, 10, 4), const Radius.circular(2)), paint)
          ..restore();
      } else {
        canvas.drawCircle(p, i.isEven ? 3.5 : 2.5, paint);
      }
    }
    canvas.drawCircle(c, r * pop, Paint()..color = Colors.white);
    final check = Path()
      ..moveTo(c.dx - 18, c.dy + 1)
      ..lineTo(c.dx - 5, c.dy + 14)
      ..lineTo(c.dx + 19, c.dy - 13);
    final metric = check.computeMetrics().first;
    canvas.drawPath(
      metric.extractPath(0, metric.length * _part(t, .3, .6, Curves.easeOut)),
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_CheckPainter old) => old.t != t || old.ink != ink;
}
