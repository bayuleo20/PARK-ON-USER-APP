import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:park_on_user/app/qris_card.dart';
import 'package:park_on_user/app/ticket_card.dart';
import 'package:park_on_user/app/widgets.dart';
import 'package:park_on_user/core/format.dart';
import 'package:park_on_user/data/models.dart';
import 'package:park_on_user/data/parking_watch.dart';

import 'helpers.dart';

void main() {
  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  Future<void> poll(WidgetTester tester) async {
    await tester.pump(ParkingPoller.interval);
    await tester.pumpAndSettle();
  }

  test('hanya perubahan setelah jawaban pertama yang dianggap baru terjadi', () {
    ParkingSession s(Map<String, dynamic> j) => ParkingSession.tryParse(j)!;
    final parked = s(sessionJson()), left = s(sessionJson(ended: true));
    final auto = s({...sessionJson(ended: true), 'status': 'auto_closed'});

    final w = ParkingWatch();
    expect(w.update(null), isNull);
    expect(w.update(parked), ParkingEvent.entered);
    expect(w.update(parked), isNull);
    expect(w.update(left), ParkingEvent.left);
    expect(w.update(left), isNull);
    expect(w.update(s(sessionJson(id: 's2'))), ParkingEvent.entered);

    expect(ParkingWatch().update(parked), isNull, reason: 'sudah parkir sebelum layar dibuka');
    expect((ParkingWatch()..update(parked)).update(auto), isNull, reason: 'ditutup sistem, bukan oleh petugas');
    expect((ParkingWatch()..update(null)).update(left), ParkingEvent.left, reason: 'masuk dan keluar di antara dua cek');
  });

  test('data sesi dari server versi lama', () {
    expect(Wallet.fromJson(walletJson()..remove('last_session')).session, isNull);
    expect(TicketStatus.fromJson(ticketViewJson()..remove('last_session')).session, isNull);
  });

  test('nama merchant dan NMID dibaca dari isi QRIS', () {
    String tag(String id, String v) => '$id${v.length.toString().padLeft(2, '0')}$v';
    final qris = tag('00', '01') +
        tag('51', tag('00', 'ID.CO.QRIS.WWW') + tag('02', 'ID1020000000001') + tag('03', 'UMI')) +
        tag('59', 'Park-On');
    expect(readQris(qris), (merchant: 'Park-On', nmid: 'ID1020000000001'));
    expect(readQris(qris.substring(0, qris.length - 2)), (merchant: null, nmid: null));
    expect(readQris('00020101021226QRIS.CONTOH'), (merchant: null, nmid: null));
  });

  test('lama parkir', () {
    expect(durationText(const Duration(seconds: 40)), 'Kurang dari 1 menit');
    expect(durationText(const Duration(minutes: 60)), '1 jam');
    expect(durationText(const Duration(minutes: 80)), '1 jam 20 menit');
  });

  testWidgets('QR kendaraan: berhasil masuk, sedang parkir, berhasil keluar', (tester) async {
    final env = TestEnv();
    await env.login();
    await env.pumpApp(tester);
    expect(find.text('Sedang parkir'), findsNothing);
    await tap(tester, 'Tampilkan QR kendaraan');
    expect(find.byType(VehicleQrCard), findsOneWidget);
    await poll(tester);
    expect(find.text('Berhasil masuk'), findsNothing);

    env.me = meJson([walletJson(balance: 48000, session: sessionJson())]);
    await poll(tester);
    expect(find.text('Berhasil masuk'), findsOneWidget);
    expect(find.text('Selamat parkir di Pasar Kepanjen'), findsOneWidget);
    expect(find.text('Rp2.000'), findsOneWidget);
    expect(find.text('Rp48.000'), findsOneWidget);
    expect(find.byType(QrImage), findsNothing);
    await tap(tester, 'Selesai');
    expect(find.text('Sedang parkir'), findsOneWidget);

    await tap(tester, 'QR kendaraan untuk keluar');
    expect(find.text('Sedang parkir'), findsOneWidget);
    expect(find.text('Berhasil masuk'), findsNothing);
    env.now = DateTime(2026, 12, 22, 10, 21);
    env.me = meJson([walletJson(balance: 48000, session: sessionJson(ended: true))]);
    await poll(tester);
    expect(find.text('Berhasil keluar'), findsOneWidget);
    expect(find.text('Parkir 1 jam 20 menit'), findsOneWidget);
    await tap(tester, 'Selesai');
    expect(find.text('Sudah keluar'), findsOneWidget);
    expect(find.text('Tampilkan QR kendaraan'), findsOneWidget);
  });

  testWidgets('sinyal putus tidak dianggap masuk atau keluar', (tester) async {
    final env = TestEnv()..me = meJson([walletJson(session: sessionJson())]);
    await env.login();
    await env.pumpApp(tester);
    await tap(tester, 'QR kendaraan untuk keluar');
    env.offline = true;
    await poll(tester);
    expect(find.text('Sedang parkir'), findsOneWidget);
    expect(find.textContaining('Berhasil'), findsNothing);
    env.offline = false;
    await poll(tester);
    expect(find.textContaining('Berhasil'), findsNothing);
  });

  testWidgets('parkir yang selesai kemarin tidak ditampilkan', (tester) async {
    final env = TestEnv()
      ..now = DateTime(2026, 12, 23, 9)
      ..me = meJson([walletJson(session: sessionJson(ended: true))]);
    await env.login();
    await env.pumpApp(tester);
    expect(find.text('Kendaraan saya'), findsOneWidget);
    expect(find.text('Sudah keluar'), findsNothing);
  });

  testWidgets('karcis: berhasil masuk, sedang parkir di daftar, berhasil keluar', (tester) async {
    Map<String, dynamic>? session;
    final env = TestEnv()
      ..on('POST /v1/public/tickets', (_) => jsonResp(200, ticketJson()))
      ..on('POST /v1/public/tickets/view', (_) => jsonResp(200, ticketViewJson(session: session)));
    await env.tickets.buy(locationId: 'l1', type: VehicleType.motor, date: env.now, plate: 'N 77 CD');
    await env.pumpApp(tester);
    await tap(tester, 'Tampilkan QR karcis');
    expect(find.byType(TicketCard), findsOneWidget);
    expect(find.text('Karcis berlaku hari ini'), findsOneWidget);

    session = sessionJson(charged: 0);
    await poll(tester);
    expect(find.text('Berhasil masuk'), findsOneWidget);
    expect(find.text('Sisa saldo'), findsNothing);
    await tap(tester, 'Tampilkan QR lagi');
    expect(find.byType(QrImage), findsOneWidget);
    expect(find.text('Sedang parkir'), findsOneWidget);
    expect(find.text('Saldo tidak dipotong'), findsNothing);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Sedang parkir di Pasar Kepanjen'), findsOneWidget);

    await tap(tester, 'QR karcis untuk keluar');
    session = sessionJson(ended: true, charged: 0);
    await poll(tester);
    expect(find.text('Berhasil keluar'), findsOneWidget);
    env.offline = true;
    await tap(tester, 'Tampilkan QR lagi');
    await poll(tester);
    expect(find.text('Sudah keluar'), findsOneWidget);
    expect(find.textContaining('Sinyal sedang lemah'), findsOneWidget);
    expect(find.byType(QrImage), findsOneWidget);
  });

  testWidgets('karcis bisa diunduh ke Galeri dan dibagikan sebagai gambar', (tester) async {
    final env = TestEnv()
      ..on('POST /v1/public/tickets', (_) => jsonResp(200, ticketJson()))
      ..on('POST /v1/public/tickets/view', (_) => jsonResp(200, ticketViewJson()));
    await env.tickets.buy(locationId: 'l1', type: VehicleType.motor, date: env.now, plate: 'N 77 CD');
    await env.pumpApp(tester);
    await tap(tester, 'Tampilkan QR karcis');

    // Gambar dibuat sekali, di luar waktu tiruan tes.
    await tester.runAsync(() async {
      await tester.tap(find.text('Bagikan'));
      for (var i = 0; i < 100 && env.qrTools.shared.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpAndSettle();
    expect(env.qrTools.shared.single, 'Karcis Park-On N 77 CD 2026-12-22');
    expect(env.qrTools.image!.take(4), [0x89, 0x50, 0x4E, 0x47]);

    await tester.tap(find.text('Unduh'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(env.qrTools.saved.single, 'Karcis Park-On N 77 CD 2026-12-22');
    expect(find.text('Tersimpan'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Unduh'), findsOneWidget);

    env.qrTools.saveError = 'Penyimpanan HP penuh.';
    await tester.tap(find.text('Unduh'));
    await tester.pumpAndSettle();
    expect(find.text('Penyimpanan HP penuh.'), findsOneWidget);
    expect(find.text('Tersimpan'), findsNothing);
  });

  testWidgets('QRIS pembayaran ditandai beda dari QR parkir, dan ditolak saat cek saldo', (tester) async {
    final env = TestEnv();
    FakeGateway(env);
    await env.tickets.buy(locationId: 'l1', type: VehicleType.motor, date: env.now, plate: 'N 77 CD');
    await env.pumpApp(tester);
    await tap(tester, 'Lanjutkan');
    expect(find.byType(QrisCard), findsOneWidget);
    expect(find.byType(TicketCard), findsNothing);
    expect(find.text('SATU QRIS UNTUK SEMUA'), findsOneWidget);
    expect(find.textContaining('NMID'), findsNothing, reason: 'isi QRIS contoh tidak memuat NMID');
    expect(find.textContaining('berganti menjadi QR karcis parkir'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await tap(tester, 'Cek saldo');
    env.qrTools.camera = '00020101021226QRIS';
    await tap(tester, 'Scan QR');
    expect(find.textContaining('Ini QRIS untuk membayar'), findsOneWidget);
  });

  testWidgets('hasil tap dengan huruf besar 2x di layar kecil tidak meluber', (tester) async {
    final env = TestEnv();
    await env.login();
    await env.pumpApp(tester);
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    await tap(tester, 'Tampilkan QR kendaraan');
    env.me = meJson([walletJson(session: sessionJson())]);
    await poll(tester);
    expect(find.text('Berhasil masuk'), findsOneWidget);
    await tap(tester, 'Selesai');
    expect(tester.takeException(), isNull);
  });
}
