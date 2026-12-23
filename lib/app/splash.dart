import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Layar pembuka: huruf logo Park-On muncul berurutan, lalu titik oranye jatuh dan memantul.
///
/// Menutupi [child] sampai animasi selesai dan app [ready], lalu memudar. [child] tetap dibangun di
/// bawahnya, jadi data mulai dimuat selama animasi. Dilewati kalau animasi dimatikan di pengaturan HP.
/// Semua digambar dari aset logo yang sudah ada, supaya bisa dikirim lewat patch Shorebird.
class SplashOverlay extends StatefulWidget {
  const SplashOverlay({super.key, required this.ready, required this.child});

  final bool ready;
  final Widget child;

  @override
  State<SplashOverlay> createState() => _SplashOverlayState();
}

class _SplashOverlayState extends State<SplashOverlay> with TickerProviderStateMixin {
  late final _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));
  late final _exit = AnimationController(vsync: this, duration: const Duration(milliseconds: 250));
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _intro.addStatusListener((_) => _maybeExit());
    _exit.addStatusListener((s) {
      if (s.isCompleted) setState(() => _done = true);
    });
    // Mulai setelah frame pertama, supaya awal animasi tidak habis saat app masih dibuka.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        _intro.value = 1;
      } else {
        _intro.forward();
      }
    });
  }

  @override
  void didUpdateWidget(SplashOverlay old) {
    super.didUpdateWidget(old);
    _maybeExit();
  }

  void _maybeExit() {
    if (widget.ready && _intro.isCompleted && _exit.isDismissed) _exit.forward();
  }

  @override
  void dispose() {
    _intro.dispose();
    _exit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          if (!_done)
            BlockSemantics(
              child: AbsorbPointer(
                child: FadeTransition(
                  opacity: ReverseAnimation(_exit),
                  child: AnnotatedRegion<SystemUiOverlayStyle>(
                    value: SystemUiOverlayStyle.light,
                    child: ColoredBox(
                      color: ParkOnColors.brand,
                      child: Center(
                        child: ScaleTransition(
                          scale: Tween(begin: 1.0, end: 1.08).animate(_exit),
                          child: AnimatedParkOnLogo(animation: _intro),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
}

/// Logo putih yang digambar per huruf menurut [animation] (0 sampai 1). Pada nilai 1 sama dengan logo asli.
class AnimatedParkOnLogo extends StatelessWidget {
  const AnimatedParkOnLogo({super.key, required this.animation, this.width = 240});

  final Animation<double> animation;
  final double width;

  // Koordinat di bawah memakai piksel logo_putih.png.
  static const _size = Size(720, 113);
  static const _dotCenter = Offset(39.5, 40);
  static const _dotRadius = 15.5;

  /// Batas tiap huruf. P dan A dipisah garis miring, K dan tanda hubung bertumpuk secara mendatar.
  static final _letters = <Path>[
    Path.combine(
      PathOperation.difference,
      Path()..addPolygon(const [Offset(0, 0), Offset(137, 0), Offset(99, 113), Offset(0, 113)], true),
      Path()..addOval(Rect.fromCircle(center: _dotCenter, radius: _dotRadius + 1)),
    ),
    Path()..addPolygon(const [Offset(137, 0), Offset(228, 0), Offset(228, 113), Offset(99, 113)], true),
    Path()..addRect(const Rect.fromLTRB(228, 0, 348, 113)),
    Path.combine(PathOperation.difference, Path()..addRect(const Rect.fromLTRB(348, 0, 508, 113)), _dash),
    _dash,
    Path()..addRect(const Rect.fromLTRB(508, 0, 619, 113)),
    Path()..addRect(const Rect.fromLTRB(619, 0, 720, 113)),
  ];
  static final _dash = Path()..addRect(const Rect.fromLTRB(434, 34, 508, 72));

  double _part(double begin, double end, Curve curve) =>
      Interval(begin, end, curve: curve).transform(animation.value);

  @override
  Widget build(BuildContext context) {
    final scale = width / _size.width;
    final logo = Image.asset('assets/brand/logo_putih.png',
        width: _size.width, height: _size.height, fit: BoxFit.fill, filterQuality: FilterQuality.medium);
    return Semantics(
      label: 'Park-On',
      image: true,
      excludeSemantics: true,
      child: SizedBox(
        width: width,
        height: _size.height * scale,
        child: FittedBox(
          child: SizedBox.fromSize(
            size: _size,
            child: AnimatedBuilder(
              animation: animation,
              builder: (context, _) {
                final drop = _part(0.42, 0.86, Curves.bounceOut);
                final ring = _part(0.58, 1, Curves.easeOut);
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (final (i, letter) in _letters.indexed)
                      _letter(letter, _part(0.04 + i * 0.05, 0.34 + i * 0.05, Curves.easeOutCubic), logo),
                    if (ring > 0 && ring < 1)
                      _circle(_dotRadius * (1 + ring * 3.2),
                          border: Border.all(color: ParkOnColors.accent.withValues(alpha: 0.7 * (1 - ring)), width: 5)),
                    if (drop > 0)
                      Transform.translate(
                        offset: Offset(0, -170 * (1 - drop)),
                        child: Opacity(
                          opacity: _part(0.42, 0.5, Curves.linear),
                          child: Stack(clipBehavior: Clip.none, children: [_circle(_dotRadius, color: ParkOnColors.accent)]),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _letter(Path path, double t, Widget logo) => Transform.translate(
        offset: Offset(0, 46 * (1 - t)),
        child: Opacity(opacity: t, child: ClipPath(clipper: _PathClipper(path), child: logo)),
      );

  Widget _circle(double radius, {Color? color, BoxBorder? border}) => Positioned.fromRect(
        rect: Rect.fromCircle(center: _dotCenter, radius: radius),
        child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, color: color, border: border)),
      );
}

class _PathClipper extends CustomClipper<Path> {
  const _PathClipper(this.path);

  final Path path;

  @override
  Path getClip(Size size) => path;

  @override
  bool shouldReclip(_PathClipper old) => old.path != path;
}
