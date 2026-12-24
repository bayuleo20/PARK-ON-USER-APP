import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import 'theme.dart';
import 'widgets.dart';

IconData vehicleIcon(VehicleType? type) => switch (type) {
      VehicleType.mobil => Icons.directions_car,
      VehicleType.trukBus => Icons.directions_bus,
      _ => Icons.two_wheeler,
    };

/// Karcis bergambar seperti karcis kertas: kepala biru, garis sobek, lalu QR untuk petugas. Warnanya sama
/// di mode gelap supaya QR bisa dipindai dan karcis mudah dikenali petugas.
class TicketCard extends StatelessWidget {
  const TicketCard({
    super.key,
    required this.qr,
    required this.plate,
    required this.date,
    this.type,
    this.areaName,
  });

  final String qr;
  final String plate;
  final String date;
  final VehicleType? type;
  final String? areaName;

  static const _muted = TextStyle(color: Color(0xFF55617A), fontSize: 14);
  static const _value = TextStyle(color: ParkOnColors.ink, fontSize: 16, fontWeight: FontWeight.w700, height: 1.3);

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: PerforatedCard(
            color: Colors.white,
            top: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(context),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 16,
                    children: [
                      Center(child: PlateView(plate)),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 16,
                        children: [
                          Expanded(child: _field('Berlaku', date)),
                          if (areaName != null) Expanded(child: _field('Daerah', areaName!)),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            bottom: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
              child: Column(
                spacing: 14,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 250),
                    child: QrImage(qr, label: 'QR karcis $plate'),
                  ),
                  const Text(
                    'Tunjukkan ke petugas parkir saat masuk dan keluar. Ini bukan QRIS untuk membayar.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: ParkOnColors.ink, fontSize: 16, height: 1.35),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _header(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          color: ParkOnColors.brand,
          borderRadius: BorderRadius.vertical(top: Radius.circular(PerforatedCard.radius)),
        ),
        child: Stack(
          children: [
            const Positioned.fill(child: CustomPaint(painter: _ParkingLotPainter())),
            Positioned(
              right: 14,
              bottom: 13,
              child: Icon(vehicleIcon(type), size: 60, color: Colors.white),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 96, 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  const ParkOnLogo(onDark: true, height: 16),
                  Text(
                    'Karcis parkir',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Colors.white, height: 1.15),
                  ),
                  Text(
                    [?type?.label, 'Harian'].join(' · '),
                    style: const TextStyle(color: ParkOnColors.brandLight, fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _field(String label, String value) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [Text(label, style: _muted), Text(value, style: _value)],
      );
}

/// Matahari oranye, gedung, dan jalan di kepala karcis.
class _ParkingLotPainter extends CustomPainter {
  const _ParkingLotPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Size(width: w, height: h) = size;
    final ground = h - 16;
    canvas.drawCircle(Offset(w - 46, 34), 20, Paint()..color = ParkOnColors.accent);
    final building = Paint()..color = Colors.white.withValues(alpha: .10);
    for (final (right, width, height) in const [(150.0, 34.0, 44.0), (112.0, 40.0, 70.0), (66.0, 30.0, 52.0), (30.0, 40.0, 82.0)]) {
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(w - right, ground - height, math.min(w, w - right + width), ground),
          topLeft: const Radius.circular(4),
          topRight: const Radius.circular(4),
        ),
        building,
      );
    }
    canvas.drawRect(Rect.fromLTRB(0, ground, w, h), Paint()..color = ParkOnColors.brandDark);
    final mark = Paint()..color = ParkOnColors.accent;
    for (var x = 8.0; x < w; x += 34) {
      canvas.drawRect(Rect.fromLTRB(x, ground + 7, math.min(w, x + 18), ground + 9.5), mark);
    }
  }

  @override
  bool shouldRepaint(_ParkingLotPainter old) => false;
}

/// Kartu bergerigi seperti karcis: dua takik setengah lingkaran dan garis putus-putus di antara [top] dan [bottom].
class PerforatedCard extends StatelessWidget {
  const PerforatedCard({super.key, required this.color, required this.top, required this.bottom, this.line});

  final Color color;
  final Color? line;
  final Widget top;
  final Widget bottom;

  static const notch = 12.0;
  static const radius = 20.0;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _half(isTop: true, child: top),
          _half(
            isTop: false,
            child: CustomPaint(foregroundPainter: _DashPainter(line ?? ParkOnColors.brandLight), child: bottom),
          ),
        ],
      );

  Widget _half({required bool isTop, required Widget child}) =>
      CustomPaint(painter: _HalfPainter(isTop: isTop, color: color), child: child);
}

/// Separuh karcis, digambar langsung. Tanpa memotong isi dan tanpa bayangan kabur, karena keduanya berat di HP
/// lama; karena itu isi karcis harus membulatkan sudutnya sendiri ([PerforatedCard.radius]).
class _HalfPainter extends CustomPainter {
  const _HalfPainter({required this.isTop, required this.color});

  final bool isTop;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const notch = Radius.circular(PerforatedCard.notch), corner = Radius.circular(PerforatedCard.radius);
    final Size(width: w, height: h) = size;
    // Separuh atas; separuh bawah adalah cerminannya. Garis sobek dibiarkan terbuka supaya tidak ikut bergaris tepi.
    final edge = Path()
      ..moveTo(notch.x, h)
      ..arcToPoint(Offset(0, h - notch.y), radius: notch, clockwise: false)
      ..lineTo(0, corner.y)
      ..arcToPoint(Offset(corner.x, 0), radius: corner)
      ..lineTo(w - corner.x, 0)
      ..arcToPoint(Offset(w, corner.y), radius: corner)
      ..lineTo(w, h - notch.y)
      ..arcToPoint(Offset(w - notch.x, h), radius: notch, clockwise: false);
    canvas.save();
    if (!isTop) {
      canvas
        ..translate(0, h)
        ..scale(1, -1);
    }
    canvas
      ..drawPath(
        edge,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.black.withValues(alpha: .10),
      )
      ..drawPath(edge, Paint()..color = color)
      ..restore();
  }

  @override
  bool shouldRepaint(_HalfPainter old) => old.isTop != isTop || old.color != color;
}

class _DashPainter extends CustomPainter {
  const _DashPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var x = PerforatedCard.notch + 8; x < size.width - PerforatedCard.notch - 8; x += 11) {
      canvas.drawLine(Offset(x, 1), Offset(x + 5, 1), paint);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}
