import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:park_on_user/core/api_exception.dart';
import 'package:park_on_user/data/account_controller.dart';
import 'package:park_on_user/data/models.dart';
import 'package:park_on_user/data/payment_orders.dart';
import 'package:park_on_user/data/ticket_controller.dart';

import 'helpers.dart';

void main() {
  Map<String, dynamic> body(dynamic r) => jsonDecode(r.body as String) as Map<String, dynamic>;

  group('isi saldo', () {
    const route = 'POST /v1/user/topups';
    final ok = jsonResp(200, topupJson('paid', balance: 100000));

    test('dicoba lagi setelah jaringan putus memakai kunci yang sama', () async {
      final env = TestEnv()..on(route, (_) => ok);
      await env.login();
      env.offline = true;
      await expectLater(env.account.topup('v1', 50000), throwsA(isA<NetworkException>()));
      env.offline = false;
      await env.account.topup('v1', 50000);
      await env.account.topup('v1', 50000);
      final keys = env.callsTo(route).map((r) => body(r)['client_txn_id']).toList();
      expect(keys[1], keys[0], reason: 'percobaan ulang');
      expect(keys[2], isNot(keys[0]), reason: 'isi saldo baru setelah yang pertama berhasil');
    });

    test('server error juga memakai kunci yang sama, penolakan pasti tidak', () async {
      final env = TestEnv()..on(route, (_) => apiError(503, 'x', 'x'));
      await env.login();
      await expectLater(env.account.topup('v1', 50000), throwsA(isA<ApiException>()));
      env.on(route, (_) => apiError(422, 'invalid_amount', 'x'));
      await expectLater(env.account.topup('v1', 50000), throwsA(isA<ApiException>()));
      env.on(route, (_) => ok);
      await env.account.topup('v1', 50000);
      final keys = env.callsTo(route).map((r) => body(r)['client_txn_id']).toList();
      expect(keys[1], keys[0]);
      expect(keys[2], isNot(keys[0]));
    });
  });

  group('isi saldo dengan QRIS', () {
    const route = 'POST /v1/user/topups';

    test('belum lunas tidak dianggap berhasil, dan diselesaikan dengan kunci yang sama', () async {
      final env = TestEnv();
      final gateway = FakeGateway(env);
      await env.login();
      final r = await env.account.topup('v1', 50000);
      expect(r.result, isNull);
      expect(r.order!.payment.isSandbox, isTrue);
      await expectLater(env.account.finishTopup(r.order!), throwsA(isA<TopupFailed>()));
      expect(env.account.topupOrders, hasLength(1));
      gateway.status = 'paid';
      expect((await env.account.finishTopup(r.order!)).balance, 100000);
      expect(env.account.topupOrders, isEmpty);
      expect(env.callsTo(route).map((r) => body(r)['client_txn_id']).toSet(), hasLength(1));
    });

    test('dibayar saat app tertutup: dituntaskan saat app dibuka lagi', () async {
      final env = TestEnv();
      final gateway = FakeGateway(env);
      await env.login();
      await env.account.topup('v1', 50000);
      gateway.status = 'paid';
      final reopened = AccountController(auth: env.auth, store: env.store, clock: () => env.now);
      await reopened.loadCache();
      expect(reopened.topupOrders.single.payment.id, 'p1');
      await reopened.syncTopups();
      expect(reopened.topupOrders, isEmpty);
      expect(env.callsTo(route).map((r) => body(r)['client_txn_id']).toSet(), hasLength(1));
    });

    test('gagal di payment gateway: percobaan berikutnya memakai kunci baru', () async {
      final env = TestEnv()..on(route, (_) => apiError(502, 'payment_gateway_error', 'x'));
      await env.login();
      await expectLater(env.account.topup('v1', 50000), throwsA(isA<ApiException>()));
      env.on(route, (_) => jsonResp(200, topupJson('expired')));
      await expectLater(env.account.topup('v1', 50000), throwsA(isA<TopupFailed>()));
      await expectLater(env.account.topup('v1', 50000), throwsA(isA<TopupFailed>()));
      expect(env.callsTo(route).map((r) => body(r)['client_txn_id']).toSet(), hasLength(3));
    });
  });

  group('akun', () {
    test('saldo dan QR terakhir bisa dibuka tanpa sinyal', () async {
      final env = TestEnv();
      await env.login();
      await env.account.refresh();
      await env.account.fetchQr('v1');
      env.offline = true;
      final reopened = AccountController(auth: env.auth, store: env.store, clock: () => env.now);
      await reopened.loadCache();
      await reopened.refresh();
      expect(reopened.account!.vehicles.single.balance, 50000);
      expect(reopened.error, isA<NetworkException>());
      expect(reopened.cachedQr('v1'), 'PV1.lama');
    });

    test('QR yang dimatikan dari HP lain dihapus dari HP ini', () async {
      final env = TestEnv();
      await env.login();
      await env.account.fetchQr('v1');
      env.on('GET /v1/user/vehicles/v1/qr', (_) => apiError(404, 'qr_not_active', 'x'));
      expect(await env.account.fetchQr('v1'), isNull);
      expect(env.account.cachedQr('v1'), isNull);
    });

    test('ganti QR yang putus di tengah jalan tidak menyisakan QR lama', () async {
      final env = TestEnv();
      await env.login();
      await env.account.fetchQr('v1');
      env.offline = true;
      await expectLater(env.account.createQr('v1'), throwsA(isA<NetworkException>()));
      expect(env.account.cachedQr('v1'), isNull);
    });
  });

  group('karcis', () {
    Future<({SavedTicket? ticket, PaymentOrder? order})> buy(TestEnv env) => env.tickets
        .buy(locationId: 'l1', type: VehicleType.motor, date: DateTime(2026, 12, 22), plate: 'N 77 CD');

    test('tersimpan di HP dan urut dari yang paling dekat', () async {
      final env = TestEnv();
      for (final (qr, date) in [('a', '2026-12-25'), ('b', '2026-12-22'), ('c', '2026-12-21')]) {
        env.on('POST /v1/public/tickets', (_) => jsonResp(200, ticketJson(qr: qr, useDate: date)));
        await buy(env);
      }
      final reopened = TicketController(transport: env.transport, store: env.store, clock: () => env.now);
      await reopened.load();
      expect(reopened.upcoming.map((t) => t.qr), ['b', 'a']);
      expect(reopened.past.map((t) => t.qr), ['c']);
    });

    test('QRIS yang dibayar saat app tertutup menjadi karcis saat app dibuka lagi', () async {
      final env = TestEnv();
      final gateway = FakeGateway(env);
      expect((await buy(env)).order, isNotNull);
      expect(env.tickets.upcoming, isEmpty);
      gateway.status = 'paid';
      final reopened = TicketController(transport: env.transport, store: env.store, clock: () => env.now);
      await reopened.load();
      expect(reopened.orders.single.plateNo, 'N77CD');
      await reopened.syncOrders();
      expect(reopened.orders, isEmpty);
      expect(reopened.upcoming.single.type, VehicleType.motor);
      expect(env.callsTo('POST /v1/public/tickets').map((r) => body(r)['ticket_id']).toSet(), hasLength(1));
    });

    test('QRIS kedaluwarsa dibuang, tanpa sinyal tetap disimpan', () async {
      final env = TestEnv();
      final gateway = FakeGateway(env);
      await buy(env);
      env.offline = true;
      await env.tickets.syncOrders();
      expect(env.tickets.orders, hasLength(1));
      env.offline = false;
      gateway.status = 'expired';
      await env.tickets.syncOrders();
      expect(env.tickets.orders, isEmpty);
    });

    test('penolakan server tidak menyimpan karcis', () async {
      final env = TestEnv()
        ..on('POST /v1/public/tickets', (_) => jsonResp(200, {'outcome': 'location_inactive', 'replayed': false}));
      await expectLater(buy(env), throwsA(isA<TicketRefused>()));
      expect(env.tickets.upcoming, isEmpty);
    });
  });
}
