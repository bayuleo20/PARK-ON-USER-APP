import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/ticket_card.dart';
import '../../app/widgets.dart';

/// Untungnya mendaftar, tampil saat app pertama kali dibuka: tiga slide yang bisa digeser atau dilewati.
///
/// Bayar sekali untuk banyak lokasi juga berlaku untuk karcis, jadi jangan ditulis "hanya untuk yang daftar".
/// Syaratnya (pengelola dan daerah sama, keluar tercatat) wajib ikut tertulis.
///
/// Ketiganya berada di satu jalan yang sama; motor maju setiap kali slide digeser. Plat dan saldo di gambar hanya
/// contoh, jadi tidak dibacakan pembaca layar dan QR-nya berupa ikon yang tidak bisa dipindai.
class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key, required this.onRegister, required this.onSkip});

  final VoidCallback onRegister;

  /// Lanjut ke beranda tanpa mendaftar.
  final VoidCallback onSkip;

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

typedef _Slide = ({String title, String text, String? note, Widget art});

const List<_Slide> _slides = [
  (
    title: 'Bayar sekali, parkir seharian',
    text: 'Daftar, lalu pindah-pindah lokasi di hari yang sama tanpa bayar lagi.',
    note: 'Di daerah dan pengelola yang sama, asal keluar dicatat petugas.',
    art: _PlacesArt(),
  ),
  (
    title: 'Tap kartu atau tunjukkan QR',
    text: 'Saldo terpotong otomatis. Tidak perlu beli karcis lagi.',
    note: null,
    art: _VehicleArt(),
  ),
  (
    title: 'Satu saldo untuk sekeluarga',
    text: 'Undang anggota. Setiap orang punya QR sendiri.',
    note: null,
    art: _SharedArt(),
  ),
];

class _IntroScreenState extends State<IntroScreen> {
  final _pages = PageController();
  final _text = ScrollController();
  int _index = 0;

  bool get _last => _index == _slides.length - 1;

  void _go(int index) {
    if (index < 0 || index >= _slides.length) return;
    if (MediaQuery.disableAnimationsOf(context)) return _pages.jumpToPage(index);
    unawaited(_pages.animateToPage(index, duration: const Duration(milliseconds: 350), curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _pages.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    // Tanpa app bar, ikon status HP harus diatur sendiri supaya putih di atas biru.
    body: AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: LayoutBuilder(
        builder: (context, box) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: LayoutBuilder(builder: (_, scene) => _scene(scene.maxHeight))),
            // Huruf sangat besar: teks digulir, tombol dan gambar tetap terlihat.
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: box.maxHeight * .7),
              child: SafeArea(top: false, child: _panel(context)),
            ),
          ],
        ),
      ),
    ),
  );

  /// Layar kecil hanya muat salah satu: gambar slide, atau motor saja kalau huruf HP sangat besar.
  Widget _scene(double height) {
    final art = height > 180, bike = height > 340 || !art;
    return ColoredBox(
      color: ParkOnColors.brand,
      child: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: _StreetPainter(_pages))),
          if (bike)
            Positioned(
              left: 0,
              right: 0,
              bottom: _StreetPainter.road - 7,
              child: AnimatedBuilder(
                animation: _pages,
                builder: (_, child) => Align(alignment: Alignment(-.86 + .86 * _page(_pages), 0), child: child),
                child: const Icon(Icons.two_wheeler, size: 76, color: Colors.white),
              ),
            ),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Align(alignment: Alignment.centerLeft, child: ParkOnLogo(onDark: true)),
                ),
                Expanded(
                  child: PageView(
                    controller: _pages,
                    onPageChanged: (i) {
                      _text.jumpTo(0);
                      setState(() => _index = i);
                    },
                    children: [
                      for (final s in _slides)
                        Padding(
                          padding: EdgeInsets.fromLTRB(24, 4, 24, _StreetPainter.road + (bike ? 60 : 12)),
                          child: ExcludeSemantics(
                            child: !art
                                ? null
                                : MediaQuery.withNoTextScaling(
                                    child: Center(
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(maxHeight: 350),
                                        child: FittedBox(child: s.art),
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _panel(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v.abs() > 100) _go(_index + (v < 0 ? 1 : -1));
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                controller: _text,
                // Semua teks ditumpuk supaya tinggi panel sama di setiap slide.
                child: Stack(
                  children: [
                    for (final (i, s) in _slides.indexed)
                      ExcludeSemantics(
                        excluding: i != _index,
                        child: AnimatedOpacity(
                          opacity: i == _index ? 1 : 0,
                          duration: const Duration(milliseconds: 200),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: 8,
                            children: [
                              Text(s.title, style: text.headlineSmall),
                              Text(s.text, style: text.bodyMedium?.copyWith(fontSize: 18)),
                              if (s.note case final note?) Note(note),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            _Dots(index: _index, count: _slides.length),
            const SizedBox(height: 16),
            BusyButton(
              label: _last ? 'Daftar sekarang' : 'Lanjut',
              onPressed: _last ? widget.onRegister : () => _go(_index + 1),
            ),
            const SizedBox(height: 4),
            TextButton(onPressed: widget.onSkip, child: Text(_last ? 'Nanti saja' : 'Lewati')),
          ],
        ),
      ),
    );
  }
}

double _page(PageController c) => c.hasClients && c.position.hasContentDimensions ? c.page ?? 0 : 0;

class _Dots extends StatelessWidget {
  const _Dots({required this.index, required this.count});

  final int index;
  final int count;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Slide ${index + 1} dari $count',
    child: Row(
      spacing: 8,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: i == index ? 28 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: i == index
                  ? ParkOnColors.accent
                  : Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: .35),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
      ],
    ),
  );
}

/// Jalan yang sama dengan `ParkingScene`, selebar layar. Gedung dan marka bergeser mengikuti slide.
class _StreetPainter extends CustomPainter {
  _StreetPainter(this.pages) : super(repaint: pages);

  final PageController pages;

  static const road = 28.0;

  @override
  void paint(Canvas canvas, Size size) {
    final Size(width: w, height: h) = size;
    final page = _page(pages), ground = h - road;
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    // Layar yang terlalu pendek tanpa matahari.
    if (h > 340) {
      canvas.drawCircle(Offset(w * .82, math.max(120, h * .25)), 44, Paint()..color = ParkOnColors.accent);
    }
    final building = Paint()..color = Colors.white.withValues(alpha: .10);
    const blocks = [(64.0, .34), (84.0, .56), (58.0, .42), (92.0, .66), (70.0, .48), (80.0, .60)];
    const gap = 12.0;
    var x = -30 - page * 60;
    for (var i = 0; x < w; i++) {
      final (width, tall) = blocks[i % blocks.length];
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(x, ground - math.min(h * tall, 360), x + width, ground),
          topLeft: const Radius.circular(6),
          topRight: const Radius.circular(6),
        ),
        building,
      );
      x += width + gap;
    }
    canvas.drawRect(Rect.fromLTRB(0, ground, w, h), Paint()..color = ParkOnColors.brandDark);
    final mark = Paint()..color = ParkOnColors.accent;
    for (var x = 8 - (page * 120) % 44; x < w; x += 44) {
      canvas.drawRect(Rect.fromLTWH(x, ground + road / 2 - 1, 24, 3), mark);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StreetPainter old) => old.pages != pages;
}

const _artTitle = TextStyle(
  fontFamily: 'PlusJakartaSans',
  fontSize: 20,
  fontWeight: FontWeight.w700,
  color: ParkOnColors.ink,
);
const _artLabel = TextStyle(fontSize: 14, color: Color(0xFF55617A));
const _parkingQr = Icon(Icons.qr_code_2, size: 132, color: ParkOnColors.ink);

/// Tiga lokasi dalam sehari: hanya yang pertama dibayar. Tarif contoh: motor di Kabupaten Malang.
class _PlacesArt extends StatelessWidget {
  const _PlacesArt();

  @override
  Widget build(BuildContext context) => const SizedBox(
    width: 300,
    child: PerforatedCard(
      color: Colors.white,
      top: Padding(
        padding: EdgeInsets.fromLTRB(20, 16, 20, 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Hari ini', style: _artTitle),
            Text('Bayar 1x', style: _artTitle),
          ],
        ),
      ),
      bottom: Padding(
        padding: EdgeInsets.fromLTRB(20, 18, 20, 18),
        child: Column(
          spacing: 14,
          children: [
            _Place('Pasar', '08.00', 'Rp2.000'),
            _Place('Alun-alun', '11.30', 'Rp0', free: true),
            _Place('Pertokoan', '16.00', 'Rp0', free: true),
          ],
        ),
      ),
    ),
  );
}

class _Place extends StatelessWidget {
  const _Place(this.name, this.time, this.price, {this.free = false});

  final String name;
  final String time;
  final String price;
  final bool free;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 12,
    children: [
      // Rambu parkir.
      Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: ParkOnColors.brand, borderRadius: BorderRadius.circular(10)),
        child: const Text(
          'P',
          style: TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 26,
            height: 1,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              name,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: ParkOnColors.ink),
            ),
            Text(time, style: _artLabel),
          ],
        ),
      ),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: free ? ParkOnColors.successSoft : ParkOnColors.accent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          price,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: free ? ParkOnColors.success : ParkOnColors.ink,
          ),
        ),
      ),
    ],
  );
}

/// Kartu Park-On di depan HP yang menampilkan saldo dan QR kendaraan.
class _VehicleArt extends StatelessWidget {
  const _VehicleArt();

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 310,
    height: 340,
    child: Stack(
      children: [
        Positioned(
          right: 0,
          child: Container(
            width: 206,
            padding: const EdgeInsets.fromLTRB(8, 22, 8, 8),
            decoration: BoxDecoration(color: ParkOnColors.ink, borderRadius: BorderRadius.circular(30)),
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
              child: const Column(
                children: [
                  Text('Saldo parkir', style: _artLabel),
                  Text(
                    'Rp50.000',
                    style: TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      color: ParkOnColors.brand,
                    ),
                  ),
                  SizedBox(height: 6),
                  _parkingQr,
                  SizedBox(height: 62),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          left: 4,
          bottom: 0,
          child: Transform.rotate(
            angle: -.12,
            child: Container(
              width: 178,
              height: 112,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: ParkOnColors.accent,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white, width: 3),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Kartu parkir', style: _artTitle),
                  Text(
                    'N 1234 AB',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1,
                      color: ParkOnColors.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Satu kartu saldo dengan tiga orang, masing-masing memegang QR.
class _SharedArt extends StatelessWidget {
  const _SharedArt();

  @override
  Widget build(BuildContext context) => const SizedBox(
    width: 290,
    child: PerforatedCard(
      color: Colors.white,
      top: Padding(
        padding: EdgeInsets.fromLTRB(16, 18, 16, 18),
        child: Column(
          children: [
            Text('Saldo bersama', style: _artLabel),
            Text(
              'Rp50.000',
              style: TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 34,
                fontWeight: FontWeight.w700,
                color: ParkOnColors.brand,
              ),
            ),
          ],
        ),
      ),
      bottom: Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 18),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _Member('Ibu', ParkOnColors.brand, Colors.white),
            _Member('Ayah', ParkOnColors.accent, ParkOnColors.ink),
            _Member('Kakak', ParkOnColors.brandLight, ParkOnColors.brandDark),
          ],
        ),
      ),
    ),
  );
}

class _Member extends StatelessWidget {
  const _Member(this.name, this.color, this.onColor);

  final String name;
  final Color color;
  final Color onColor;

  @override
  Widget build(BuildContext context) => Column(
    spacing: 6,
    children: [
      CircleAvatar(
        radius: 28,
        backgroundColor: color,
        child: Icon(Icons.person_outline, size: 32, color: onColor),
      ),
      Text(
        name,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ParkOnColors.ink),
      ),
      const Icon(Icons.qr_code_2, size: 48, color: ParkOnColors.ink),
    ],
  );
}
