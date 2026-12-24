import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/ticket_card.dart';
import '../../app/widgets.dart';

/// Pengenalan fitur saat app pertama kali dibuka: tiga slide yang bisa digeser atau dilewati.
///
/// Ketiganya berada di satu jalan yang sama; motor maju setiap kali slide digeser. Plat dan saldo di gambar hanya
/// contoh, jadi tidak dibacakan pembaca layar dan QR-nya berupa ikon yang tidak bisa dipindai.
class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key, required this.onDone});

  /// Dipanggil dari "Mulai" maupun "Lewati".
  final VoidCallback onDone;

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

typedef _Slide = ({String title, String text, Widget art});

const List<_Slide> _slides = [
  (title: 'Beli karcis dari HP', text: 'Tanpa daftar. Bayar sekali, berlaku seharian.', art: _TicketArt()),
  (title: 'Parkir pakai QR kendaraan', text: 'Isi saldo, lalu tunjukkan QR saat masuk dan keluar.', art: _VehicleArt()),
  (title: 'Satu saldo untuk sekeluarga', text: 'Undang anggota. Setiap orang punya QR sendiri.', art: _SharedArt()),
];

class _IntroScreenState extends State<IntroScreen> {
  final _pages = PageController();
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: LayoutBuilder(
          builder: (context, box) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _scene(context)),
              // Huruf sangat besar: teks digulir, tombol dan gambar tetap terlihat.
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: box.maxHeight * .7),
                child: SafeArea(top: false, child: _panel(context)),
              ),
            ],
          ),
        ),
      );

  Widget _scene(BuildContext context) => ColoredBox(
        color: ParkOnColors.brand,
        child: Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: _StreetPainter(_pages))),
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
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 4, 0),
                    child: Row(
                      children: [
                        const ParkOnLogo(onDark: true),
                        const Spacer(),
                        // Tempatnya tetap ada di slide terakhir supaya gambar tidak bergeser.
                        Visibility.maintain(
                          visible: !_last,
                          child: TextButton(
                            style: TextButton.styleFrom(foregroundColor: Colors.white),
                            onPressed: _last ? null : widget.onDone,
                            child: const Text('Lewati'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: PageView(
                      controller: _pages,
                      onPageChanged: (i) => setState(() => _index = i),
                      children: [
                        for (final s in _slides)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(24, 8, 24, _StreetPainter.road + 60),
                            child: ExcludeSemantics(
                              child: MediaQuery.withNoTextScaling(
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

  Widget _panel(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v.abs() > 100) _go(_index + (v < 0 ? 1 : -1));
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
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
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            _Dots(index: _index, count: _slides.length),
            const SizedBox(height: 20),
            BusyButton(label: _last ? 'Mulai' : 'Lanjut', onPressed: _last ? widget.onDone : () => _go(_index + 1)),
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
    // Di bawah tombol Lewati supaya tulisannya terbaca; layar yang terlalu pendek tanpa matahari.
    if (h > 260) {
      canvas.drawCircle(Offset(w * .82, math.max(148, h * .27)), 44, Paint()..color = ParkOnColors.accent);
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

/// Karcis kertas: judul dan plat, garis sobek, lalu QR.
class _TicketArt extends StatelessWidget {
  const _TicketArt();

  @override
  Widget build(BuildContext context) => Transform.rotate(
        angle: -.05,
        child: const SizedBox(
          width: 230,
          child: PerforatedCard(
            color: Colors.white,
            top: Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 18),
              child: Column(
                spacing: 12,
                children: [Text('Karcis parkir', style: _artTitle), PlateView('N 1234 AB')],
              ),
            ),
            bottom: Padding(padding: EdgeInsets.symmetric(vertical: 10), child: _parkingQr),
          ),
        ),
      );
}

/// HP yang menampilkan saldo dan QR kendaraan.
class _VehicleArt extends StatelessWidget {
  const _VehicleArt();

  @override
  Widget build(BuildContext context) => Container(
        width: 210,
        padding: const EdgeInsets.fromLTRB(8, 24, 8, 8),
        decoration: BoxDecoration(color: ParkOnColors.ink, borderRadius: BorderRadius.circular(30)),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
          child: const Column(
            children: [
              Text('Saldo parkir', style: _artLabel),
              Text('Rp50.000', style: TextStyle(
                fontFamily: 'PlusJakartaSans', fontSize: 26, fontWeight: FontWeight.w700, color: ParkOnColors.brand,
              )),
              SizedBox(height: 10),
              PlateView('N 1234 AB'),
              SizedBox(height: 6),
              _parkingQr,
            ],
          ),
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
                Text('Rp50.000', style: TextStyle(
                  fontFamily: 'PlusJakartaSans', fontSize: 34, fontWeight: FontWeight.w700, color: ParkOnColors.brand,
                )),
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
          CircleAvatar(radius: 28, backgroundColor: color, child: Icon(Icons.person_outline, size: 32, color: onColor)),
          Text(name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ParkOnColors.ink)),
          const Icon(Icons.qr_code_2, size: 48, color: ParkOnColors.ink),
        ],
      );
}
