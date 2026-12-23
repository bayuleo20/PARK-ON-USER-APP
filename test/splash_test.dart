// Layar pembuka: menunggu animasi dan app siap, lalu tidak menghalangi sentuhan.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:park_on_user/app/splash.dart';

void main() {
  var taps = 0;
  Widget app({required bool ready, bool noAnimation = false}) => MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: noAnimation),
          child: SplashOverlay(ready: ready, child: child!),
        ),
        home: Scaffold(body: Center(child: TextButton(onPressed: () => taps++, child: const Text('Isi')))),
      );
  final logo = find.byType(AnimatedParkOnLogo);
  setUp(() => taps = 0);

  testWidgets('menutup app selama animasi, lalu hilang', (tester) async {
    await tester.pumpWidget(app(ready: true));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text('Isi'), warnIfMissed: false);
    expect(logo, findsOneWidget);
    expect(taps, 0);

    await tester.pumpAndSettle();
    await tester.tap(find.text('Isi'));
    expect(logo, findsNothing);
    expect(taps, 1);
  });

  testWidgets('tetap tampil sampai app siap', (tester) async {
    await tester.pumpWidget(app(ready: false));
    await tester.pumpAndSettle();
    expect(logo, findsOneWidget);

    await tester.pumpWidget(app(ready: true));
    await tester.pumpAndSettle();
    expect(logo, findsNothing);
  });

  testWidgets('animasi dimatikan di HP: huruf langsung lengkap lalu app terbuka', (tester) async {
    await tester.pumpWidget(app(ready: false, noAnimation: true));
    await tester.pump();
    expect(tester.widget<AnimatedParkOnLogo>(logo).animation.value, 1);

    await tester.pumpWidget(app(ready: true, noAnimation: true));
    await tester.pumpAndSettle();
    expect(logo, findsNothing);
  });
}
