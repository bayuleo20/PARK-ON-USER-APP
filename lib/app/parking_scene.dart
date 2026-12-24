import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import 'theme.dart';

IconData vehicleIcon(VehicleType? type) => switch (type) {
      VehicleType.mobil => Icons.directions_car,
      VehicleType.trukBus => Icons.directions_bus,
      _ => Icons.two_wheeler,
    };

/// Kepala kartu bergambar untuk semua yang berurusan dengan parkir (karcis, QR kendaraan, saldo): biru brand,
/// matahari, gedung, dan jalan. Tidak dipakai di layar QRIS, supaya pembayaran langsung terlihat beda.
class ParkingHeader extends StatelessWidget {
  const ParkingHeader({super.key, required this.title, required this.subtitle, this.type});

  final String title;
  final String subtitle;
  final VehicleType? type;

  @override
  Widget build(BuildContext context) => ParkingScene(
        radius: 20,
        vehicle: vehicleIcon(type),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 96, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              const ParkOnLogo(onDark: true, height: 16),
              Text(
                title,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Colors.white, height: 1.15),
              ),
              Text(
                subtitle,
                style: const TextStyle(color: ParkOnColors.brandLight, fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      );
}

/// Latar biru dengan gambar tempat parkir di kanan bawah. [radius] membulatkan sudut atas saja.
class ParkingScene extends StatelessWidget {
  const ParkingScene({super.key, required this.child, required this.vehicle, this.radius = 0, this.vehicleSize = 60});

  final Widget child;
  final IconData vehicle;
  final double radius;
  final double vehicleSize;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: ParkOnColors.brand,
          borderRadius: BorderRadius.vertical(top: Radius.circular(radius)),
        ),
        child: Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: _ScenePainter(vehicleSize / 60))),
            Positioned(
              right: 14,
              bottom: 16 - vehicleSize * .05,
              child: Icon(vehicle, size: vehicleSize, color: Colors.white),
            ),
            child,
          ],
        ),
      );
}

/// Matahari oranye, gedung, dan jalan. [scale] memperbesar semuanya kecuali jalan.
class _ScenePainter extends CustomPainter {
  const _ScenePainter(this.scale);

  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final Size(width: w, height: h) = size;
    final ground = h - 16;
    canvas.drawCircle(Offset(w - 46 * scale, math.max(34, ground - 88 * scale)), 20 * scale, Paint()..color = ParkOnColors.accent);
    final building = Paint()..color = Colors.white.withValues(alpha: .10);
    for (final (right, width, tall) in const [(150.0, 34.0, 44.0), (112.0, 40.0, 70.0), (66.0, 30.0, 52.0), (30.0, 40.0, 82.0)]) {
      final height = math.min(tall, (ground - 12) / scale);
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(w - right * scale, ground - height * scale, math.min(w, w + (width - right) * scale), ground),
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
  bool shouldRepaint(_ScenePainter old) => old.scale != scale;
}
