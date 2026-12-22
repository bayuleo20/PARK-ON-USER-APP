import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:park_on_user/app/qris_view.dart';
import 'package:park_on_user/app/widgets.dart';
import 'package:park_on_user/data/models.dart';
import 'package:park_on_user/features/tickets/ticket_screen.dart';

import 'helpers.dart';

void main() {
  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester) async {
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
  }

  Future<void> openLogin(WidgetTester tester) async {
    await tap(tester, 'Saya punya kartu Park-On');
    await tap(tester, 'QR kendaraan dan akun');
  }

  Future<void> fillCard(WidgetTester tester) async {
    await tester.enterText(find.byType(TextField).first, 'n 1234 ab');
    await tester.enterText(find.byType(TextField).last, '9f3a');
    await tester.pumpAndSettle();
  }

  testWidgets('masuk dengan OTP lalu melihat saldo', (tester) async {
    final env = TestEnv();
    await env.pumpApp(tester);
    expect(find.byType(TextField), findsNothing);
    await openLogin(tester);
    await tester.enterText(find.byType(TextField), '0813 0000 1111');
    await tap(tester, 'Kirim kode');
    expect(find.textContaining('Kodenya 123456'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '123456');
    await tester.pumpAndSettle();
    expect(find.text('Kendaraan saya'), findsOneWidget);
    expect(find.text('N 1234 AB'), findsOneWidget);
    expect(find.text('Rp50.000'), findsOneWidget);
  });

  testWidgets('tanpa masuk: beli karcis dari beranda, nomor HP tidak diminta', (tester) async {
    final env = TestEnv()
      ..on('GET /v1/public/locations', (_) => jsonResp(200, {
            'items': [
              {'id': 'l1', 'name': 'Pasar Kepanjen', 'area_name': 'Kabupaten Malang', 'tenant_name': 'Kab. Malang'},
            ],
          }))
      ..on('GET /v1/public/tickets/quote', (_) => jsonResp(200, {'outcome': 'accepted', 'price': 2000, 'use_date': 'x'}))
      ..on('POST /v1/public/tickets', (_) => jsonResp(200, ticketJson()));
    await env.pumpApp(tester);
    await tap(tester, 'Saya pengunjung');
    await tap(tester, 'Pasar Kepanjen');
    await tap(tester, 'Motor');
    await tap(tester, 'Hari ini');
    await tap(tester, 'Lanjut');
    await tester.enterText(find.byType(TextField), 'n 77 cd');
    await tester.pumpAndSettle();
    await tap(tester, 'Lanjut');
    await tap(tester, 'Plat benar, bayar Rp2.000');
    expect(find.byType(QrPanel), findsOneWidget);
    await back(tester);
    expect(find.text('Karcis di HP ini'), findsOneWidget);
    expect(find.text('N 77 CD'), findsOneWidget);
    expect(env.calls.where((c) => c.url.path.startsWith('/v1/user')), isEmpty);
  });

  testWidgets('kembali dari layar masuk, lalu buka bantuan', (tester) async {
    final env = TestEnv();
    await env.pumpApp(tester);
    await openLogin(tester);
    await tester.enterText(find.byType(TextField), '081300001111');
    await tap(tester, 'Kirim kode');
    await back(tester);
    expect(find.text('Kirim kode'), findsOneWidget);
    await back(tester);
    await back(tester);
    expect(find.text('Mau parkir?'), findsOneWidget);
    await tap(tester, 'Bantuan');
    expect(find.text('Kartu saya hilang.'), findsOneWidget);
  });

  testWidgets('sesi berakhir kembali ke beranda dengan ajakan masuk lagi', (tester) async {
    final env = TestEnv();
    await env.login();
    env
      ..on('GET /v1/user/me', (_) => apiError(401, 'unauthorized', 'token ditolak'))
      ..on('POST /v1/user/refresh', (_) => apiError(401, 'unauthorized', 'token ditolak'));
    await env.pumpApp(tester);
    expect(find.text('Sesi berakhir. Silakan masuk lagi.'), findsOneWidget);
    expect(find.text('Saya pengunjung'), findsOneWidget);
    await tap(tester, 'Masuk lagi');
    expect(find.text('Nomor HP'), findsOneWidget);
  });

  testWidgets('beranda dengan huruf besar 2x di layar kecil tidak meluber', (tester) async {
    final env = TestEnv();
    await env.pumpApp(tester);
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    await tap(tester, 'Saya punya kartu Park-On');
    await tap(tester, 'Cek saldo');
    await tap(tester, 'Di mana nomor kartu saya?');
    expect(tester.takeException(), isNull);
    await back(tester);
    await tap(tester, 'QR kendaraan dan akun');
    expect(tester.takeException(), isNull);
  });

  testWidgets('tanpa masuk: cek saldo dengan plat dan nomor kartu, lalu isi saldo', (tester) async {
    var balance = 50000;
    final env = TestEnv()
      ..on('POST /v1/public/balance',
          (_) => jsonResp(200, {'plate_no': 'N1234AB', 'vehicle_type': 'motor', 'balance': balance}))
      ..on('POST /v1/public/topups', (_) {
        balance = 100000;
        return jsonResp(200, topupJson('paid', balance: balance));
      });
    await env.pumpApp(tester);
    await tap(tester, 'Saya punya kartu Park-On');
    await tap(tester, 'Cek saldo');
    // Judul layar juga bertuliskan "Cek saldo".
    Future<void> submit() async {
      await tester.tap(find.widgetWithText(FilledButton, 'Cek saldo'));
      await tester.pumpAndSettle();
    }

    await submit();
    expect(find.text('Isi plat nomor.'), findsOneWidget);
    await fillCard(tester);
    await submit();
    expect(env.callsTo('POST /v1/public/balance').single.body, '{"plate":"N 1234 AB","card_suffix":"9F3A"}');
    expect(find.text('Rp50.000'), findsOneWidget);
    await tap(tester, 'Isi saldo');
    await tap(tester, 'Bayar Rp50.000');
    expect(env.callsTo('POST /v1/public/topups').single.body, contains('"card_suffix":"9F3A"'));
    expect(find.text('Saldo sekarang Rp100.000'), findsOneWidget);
    await tap(tester, 'Selesai');
    expect(find.text('Rp100.000'), findsOneWidget);
    expect(env.calls.where((c) => c.url.path.startsWith('/v1/user')), isEmpty);
  });

  testWidgets('nomor kartu tidak cocok menampilkan pesan server', (tester) async {
    final env = TestEnv()
      ..on('POST /v1/public/balance', (_) => apiError(404, 'vehicle_not_found', 'plat atau nomor kartu tidak cocok'));
    await env.pumpApp(tester);
    await tap(tester, 'Saya punya kartu Park-On');
    await tap(tester, 'Isi saldo');
    await fillCard(tester);
    await tap(tester, 'Lanjut');
    expect(find.text('Plat atau nomor kartu tidak cocok.'), findsOneWidget);
    expect(find.text('Pilih nominal'), findsNothing);
  });

  testWidgets('tanpa masuk: isi saldo QRIS bisa dilanjutkan setelah app ditutup', (tester) async {
    final env = TestEnv();
    final gateway = FakeGateway(env);
    await env.cards.topup((plate: 'N 1234 AB', suffix: '9F3A'), 50000);
    final sent = env.callsTo('POST /v1/public/topups').single.body;
    await env.pumpApp(tester);
    await tap(tester, 'Lanjutkan');
    expect(find.byType(QrPanel), findsOneWidget);
    gateway.status = 'paid';
    await tester.pump(QrisView.pollInterval);
    await tester.pumpAndSettle();
    expect(find.text('Saldo sekarang Rp100.000'), findsOneWidget);
    // Permintaan yang sama persis, jadi tidak ada pembayaran kedua.
    expect(env.callsTo('POST /v1/public/topups').map((c) => c.body).toSet(), {sent});
    await tap(tester, 'Selesai');
    expect(find.text('Isi saldo belum selesai dibayar'), findsNothing);
    expect(env.store.values, isEmpty);
  });

  testWidgets('kode salah menampilkan pesan server', (tester) async {
    final env = TestEnv()
      ..on('POST /v1/user/otp/verify', (_) => apiError(401, 'otp_invalid', 'kode salah atau sudah kedaluwarsa'));
    await env.pumpApp(tester);
    await openLogin(tester);
    await tester.enterText(find.byType(TextField), '081300001111');
    await tap(tester, 'Kirim kode');
    await tester.enterText(find.byType(TextField), '000000');
    await tester.pumpAndSettle();
    expect(find.text('Kode salah atau sudah kedaluwarsa.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('QR kendaraan tampil tanpa sinyal setelah pernah dibuka', (tester) async {
    final env = TestEnv();
    await env.login();
    await env.pumpApp(tester);
    await tap(tester, 'Tampilkan QR');
    expect(find.byType(QrPanel), findsOneWidget);
    await back(tester);
    env.offline = true;
    await tap(tester, 'Tampilkan QR');
    expect(find.byType(QrPanel), findsOneWidget);
    expect(find.text('Sinyal sedang lemah'), findsOneWidget);
  });

  testWidgets('isi saldo dengan nominal ketikan', (tester) async {
    final env = TestEnv()
      ..on('POST /v1/user/topups', (_) => jsonResp(200, {...topupJson('paid', balance: 125000), 'amount': 75000}));
    await env.login();
    await env.pumpApp(tester);
    await tap(tester, 'Isi saldo');
    await tester.enterText(find.byType(TextField), '5000');
    await tester.pumpAndSettle();
    expect(find.text('Antara Rp10.000 dan Rp2.000.000'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '75000');
    await tester.pumpAndSettle();
    await tap(tester, 'Bayar Rp75.000');
    expect(find.text('Saldo sekarang Rp125.000'), findsOneWidget);
    expect(env.callsTo('POST /v1/user/topups').single.body, contains('"amount":75000'));
  });

  // Layar QRIS terus memantau status, jadi pumpAndSettle hanya dipakai setelah layarnya hilang.
  testWidgets('isi saldo dengan QRIS: tunggu lunas, tutup layar, lanjutkan', (tester) async {
    final env = TestEnv();
    final gateway = FakeGateway(env);
    await env.login();
    await env.pumpApp(tester);
    await tap(tester, 'Isi saldo');
    await tap(tester, 'Bayar Rp50.000');
    expect(find.byType(QrPanel), findsOneWidget);
    expect(find.text('Salin alamat QRIS'), findsOneWidget);
    await tester.pump(QrisView.pollInterval);
    expect(find.textContaining('Saldo bertambah'), findsNothing);

    await back(tester);
    expect(find.text('Isi saldo belum selesai dibayar'), findsOneWidget);
    await tap(tester, 'Lanjutkan');
    env.offline = true;
    await tester.pump(QrisView.pollInterval);
    await tester.pump();
    expect(find.text('Status pembayaran belum bisa dicek'), findsOneWidget);
    env.offline = false;
    gateway.status = 'paid';
    await tester.pump(QrisView.pollInterval);
    await tester.pumpAndSettle();
    expect(find.text('Saldo bertambah Rp50.000'), findsOneWidget);
    expect(find.text('Saldo sekarang Rp100.000'), findsOneWidget);
    await tap(tester, 'Selesai');
    expect(find.text('Isi saldo belum selesai dibayar'), findsNothing);
  });

  testWidgets('QRIS kedaluwarsa kembali ke pilihan nominal', (tester) async {
    final env = TestEnv();
    final gateway = FakeGateway(env);
    await env.login();
    await env.pumpApp(tester);
    await tap(tester, 'Isi saldo');
    await tap(tester, 'Bayar Rp50.000');
    gateway.status = 'expired';
    await tester.pump(QrisView.pollInterval);
    await tester.pumpAndSettle();
    expect(find.text('Waktu pembayaran habis'), findsOneWidget);
    await tap(tester, 'Buat pembayaran baru');
    expect(find.text('Pilih nominal'), findsOneWidget);
    expect(env.account.topupOrders, isEmpty);
  });

  testWidgets('blokir kartu meminta konfirmasi', (tester) async {
    final env = TestEnv();
    env.on('POST /v1/user/vehicles/v1/cards/c1/block', (_) {
      env.me = {
        'phone': '+62813****1111',
        'vehicles': [vehicleJson(cardStatus: 'blocked')],
      };
      return jsonResp(200, <String, dynamic>{});
    });
    await env.login();
    await env.pumpApp(tester);
    await tap(tester, 'Kelola kartu dan QR');
    await tap(tester, 'Blokir');
    await tap(tester, 'Batal');
    expect(env.callsTo('POST /v1/user/vehicles/v1/cards/c1/block'), isEmpty);
    await tap(tester, 'Blokir');
    await tap(tester, 'Blokir');
    expect(env.callsTo('POST /v1/user/vehicles/v1/cards/c1/block'), hasLength(1));
    expect(find.text('Diblokir'), findsOneWidget);
  });

  testWidgets('beli karcis langkah demi langkah, lalu tetap ada setelah keluar', (tester) async {
    final env = TestEnv()
      ..on('GET /v1/public/locations', (_) => jsonResp(200, {
            'items': [
              {'id': 'l1', 'name': 'Pasar Kepanjen', 'area_name': 'Kabupaten Malang', 'tenant_name': 'Kab. Malang'},
            ],
          }))
      ..on('GET /v1/public/tickets/quote', (_) => jsonResp(200, {'outcome': 'accepted', 'price': 2000, 'use_date': 'x'}))
      ..on('POST /v1/public/tickets', (_) => jsonResp(200, ticketJson()));
    await env.login();
    await env.pumpApp(tester);
    await tap(tester, 'Karcis');
    await tap(tester, 'Beli karcis');
    await tap(tester, 'Pasar Kepanjen');
    await tap(tester, 'Motor');
    await tap(tester, 'Hari ini');
    expect(find.text('Harga karcis: Rp2.000'), findsOneWidget);
    await tap(tester, 'Lanjut');
    await tester.enterText(find.byType(TextField), 'n 77 cd');
    await tester.pumpAndSettle();
    await tap(tester, 'Lanjut');
    await tap(tester, 'Plat benar, bayar Rp2.000');
    // Server status belum menjawab dengan benar (404), QR tetap tampil.
    expect(find.byType(QrPanel), findsOneWidget);
    await back(tester);
    await tap(tester, 'Akun');
    await tap(tester, 'Keluar dari akun');
    await tap(tester, 'Keluar');
    expect(find.text('Karcis di HP ini'), findsOneWidget);
    expect(find.text('N 77 CD'), findsOneWidget);
    expect(env.store.values.keys, ['tickets']);
  });

  testWidgets('karcis QRIS yang belum dibayar bisa dilanjutkan dari beranda', (tester) async {
    final env = TestEnv();
    final gateway = FakeGateway(env);
    await env.tickets.buy(locationId: 'l1', type: VehicleType.motor, date: env.now, plate: 'N 77 CD');
    await env.pumpApp(tester);
    await tap(tester, 'Lanjutkan');
    expect(find.text('Rp2.000'), findsOneWidget);
    gateway.status = 'paid';
    await tester.pump(QrisView.pollInterval);
    await tester.pumpAndSettle();
    expect(find.byType(TicketScreen), findsOneWidget);
    await back(tester);
    expect(find.text('Pembayaran karcis belum selesai'), findsNothing);
    expect(find.text('N 77 CD'), findsOneWidget);
  });

  testWidgets('huruf besar 2x di layar kecil tidak meluber', (tester) async {
    final env = TestEnv();
    await env.login();
    await env.pumpApp(tester);
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    await tap(tester, 'Isi saldo');
    await back(tester);
    await tap(tester, 'Kelola kartu dan QR');
    expect(tester.takeException(), isNull);
  });

  test('status karcis', () {
    TicketStatus s(String state, {String? parked}) => TicketStatus(
          state: state,
          validFrom: DateTime(2026, 12, 22),
          validUntil: DateTime(2026, 12, 23),
          useDate: DateTime(2026, 12, 22),
          parkedLocationName: parked,
        );
    final day = DateTime(2026, 12, 22, 9);
    expect(describeTicket(s('unused'), day).title, 'Karcis berlaku hari ini');
    expect(describeTicket(s('used'), day).title, 'Karcis berlaku hari ini');
    expect(describeTicket(s('used', parked: 'Pasar'), day).title, 'Sedang parkir di Pasar');
    expect(describeTicket(s('unused'), DateTime(2026, 12, 21)).title, 'Belum bisa dipakai');
    expect(describeTicket(s('used'), DateTime(2026, 12, 23)).title, 'Karcis sudah berakhir');
    expect(describeTicket(s('forfeited'), day).tone, Tone.error);
    expect(describeTicket(s('void'), day).tone, Tone.error);
  });
}
