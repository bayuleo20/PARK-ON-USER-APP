// Slide pengenalan: sekali saja untuk pengguna baru, bisa dilewati, dan berujung ke pendaftaran.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:park_on_user/features/intro/intro_screen.dart';

import 'helpers.dart';

void main() {
  // Gambar slide berukuran tetap, jadi diuji dengan font asli (font bawaan test jauh lebih lebar).
  setUpAll(() async {
    for (final (family, weights) in [('Inter', [400, 500, 600, 700]), ('PlusJakartaSans', [600, 700])]) {
      final loader = FontLoader(family);
      for (final w in weights) {
        loader.addFont(File('assets/fonts/$family-$w.ttf').readAsBytes().then(ByteData.sublistView));
      }
      await loader.load();
    }
  });

  final intro = find.byType(IntroScreen);

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<void> reopen(WidgetTester tester, TestEnv old) async {
    await tester.pumpWidget(const SizedBox());
    final env = TestEnv();
    env.store.values.addAll(old.store.values);
    await env.pumpApp(tester, introSeen: false);
  }

  testWidgets('pengguna baru: tiga slide, lalu daftar; kembali dari pendaftaran ke beranda', (tester) async {
    final env = TestEnv();
    await env.pumpApp(tester, introSeen: false);
    expect(find.text('Lewati'), findsOneWidget);
    await tap(tester, 'Lanjut');
    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('Nanti saja'), findsOneWidget);
    await tap(tester, 'Daftar sekarang');
    expect(find.text('Ketik email Anda'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Mau parkir?'), findsOneWidget);
    await reopen(tester, env);
    expect(intro, findsNothing);
    expect(find.text('Mau parkir?'), findsOneWidget);
  });

  testWidgets('dilewati: langsung ke beranda dan tidak tampil lagi', (tester) async {
    final env = TestEnv();
    await env.pumpApp(tester, introSeen: false);
    await tap(tester, 'Lewati');
    expect(find.text('Mau parkir?'), findsOneWidget);
    await reopen(tester, env);
    expect(intro, findsNothing);
  });

  testWidgets('yang sudah masuk sebelum app diperbarui tidak melihat slide, juga setelah keluar', (tester) async {
    final env = TestEnv();
    await env.login();
    await env.pumpApp(tester, introSeen: false);
    expect(find.text('Kendaraan saya'), findsOneWidget);
    await env.auth.logout();
    await tester.pumpAndSettle();
    expect(intro, findsNothing);
    expect(find.text('Mau parkir?'), findsOneWidget);
  });

  testWidgets('huruf besar 2x di layar kecil tidak meluber', (tester) async {
    final env = TestEnv();
    await env.pumpApp(tester, introSeen: false);
    tester.view.physicalSize = const Size(640, 1136);
    tester.view.devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    await tap(tester, 'Lanjut');
    await tap(tester, 'Lanjut');
    expect(tester.takeException(), isNull);
    expect(find.text('Daftar sekarang'), findsOneWidget);
  });
}
