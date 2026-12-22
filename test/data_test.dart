import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:park_on_user/core/api_exception.dart';
import 'package:park_on_user/data/account_controller.dart';
import 'package:park_on_user/data/models.dart';
import 'package:park_on_user/data/ticket_controller.dart';

import 'helpers.dart';

void main() {
  Map<String, dynamic> body(dynamic r) => jsonDecode(r.body as String) as Map<String, dynamic>;

  group('isi saldo', () {
    const route = 'POST /v1/user/topups';
    final ok = jsonResp(200, {'amount': 50000, 'balance': 100000});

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
    Future<SavedTicket> buy(TestEnv env) => env.tickets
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

    test('penolakan server tidak menyimpan karcis', () async {
      final env = TestEnv()
        ..on('POST /v1/public/tickets', (_) => jsonResp(200, {'outcome': 'location_inactive', 'replayed': false}));
      await expectLater(buy(env), throwsA(isA<TicketRefused>()));
      expect(env.tickets.upcoming, isEmpty);
    });
  });
}
