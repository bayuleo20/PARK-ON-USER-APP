import 'dart:convert';

import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:park_on_user/app/app.dart';
import 'package:park_on_user/app/services.dart';
import 'package:park_on_user/core/api_transport.dart';
import 'package:park_on_user/core/auth_service.dart';
import 'package:park_on_user/core/config.dart';
import 'package:park_on_user/core/secure_store.dart';
import 'package:park_on_user/data/account_controller.dart';
import 'package:park_on_user/data/ticket_controller.dart';

typedef Handler = Future<http.Response> Function(http.Request);

http.Response jsonResp(int status, Object body) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status, headers: {'content-type': 'application/json'});

http.Response apiError(int status, String code, String message) =>
    jsonResp(status, {'code': code, 'message': message, 'request_id': 'r'});

/// Backend palsu dan HP palsu (penyimpanan di memori). [offline] = tanpa sinyal.
class TestEnv {
  TestEnv() {
    on('POST /v1/user/otp/request', (_) => jsonResp(200, {'expires_in': 600, 'dev_code': '123456'}));
    on('POST /v1/user/otp/verify', (_) => jsonResp(200, tokens()));
    on('POST /v1/user/refresh', (_) => jsonResp(200, tokens()));
    on('POST /v1/user/logout', (_) => http.Response('', 204));
    on('GET /v1/user/me', (_) => jsonResp(200, me));
    on('GET /v1/user/vehicles/v1/qr', (_) => jsonResp(200, qrBody('PV1.lama')));
  }

  DateTime now = DateTime(2026, 12, 22, 9);
  bool offline = false;
  final store = MemorySecureStore();
  final calls = <http.Request>[];
  final _handlers = <String, Handler>{};
  int _issued = 0;

  Map<String, dynamic> me = {
    'phone': '+62813****1111',
    'vehicles': [vehicleJson()],
  };

  late final transport = ApiTransport(
    baseUrl: Uri.parse('http://test.local'),
    client: MockClient((req) async {
      calls.add(req);
      if (offline) throw http.ClientException('tanpa sinyal');
      final h = _handlers['${req.method} ${req.url.path}'];
      return h == null ? apiError(404, 'not_found', 'tidak ada') : await h(req);
    }),
  );
  late final auth = AuthService(transport: transport, store: store, clock: () => now);
  late final account = AccountController(auth: auth, store: store, clock: () => now);
  late final tickets = TicketController(transport: transport, store: store, clock: () => now);

  void on(String route, http.Response Function(http.Request) h) => _handlers[route] = (r) async => h(r);
  void onAsync(String route, Handler h) => _handlers[route] = h;

  List<http.Request> callsTo(String route) => calls.where((r) => '${r.method} ${r.url.path}' == route).toList();

  Map<String, dynamic> tokens() {
    _issued++;
    return {
      'access_token': 'A$_issued',
      'access_expires_at': now.add(const Duration(minutes: 15)).toUtc().toIso8601String(),
      'refresh_token': 'R$_issued',
      'refresh_expires_at': now.add(const Duration(days: 30)).toUtc().toIso8601String(),
    };
  }

  Future<void> login() => auth.verifyOtp(phone: '+6281300001111', code: '123456');

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(Services(
      config: AppConfig(apiBaseUrl: Uri.parse('http://test.local')),
      auth: auth,
      account: account,
      tickets: tickets,
      clock: () => now,
      child: const ParkOnUserApp(),
    ));
    await tester.pumpAndSettle();
  }
}

Map<String, dynamic> vehicleJson({int balance = 50000, bool qrActive = true, String cardStatus = 'assigned'}) => {
      'id': 'v1',
      'plate_no': 'N1234AB',
      'vehicle_type': 'motor',
      'balance': balance,
      'qr_active': qrActive,
      'max_cards': 3,
      'cards': [
        {'id': 'c1', 'uid_suffix': '9F3A', 'status': cardStatus, 'assigned_at': '2026-12-21T03:00:00Z'},
      ],
    };

Map<String, dynamic> qrBody(String qr) => {'vehicle_id': 'v1', 'plate_no': 'N1234AB', 'qr': qr, 'qr_version': 1};

Map<String, dynamic> ticketJson({String qr = 'https://contoh.id/karcis#PO1.abc', String useDate = '2026-12-22'}) => {
      'outcome': 'accepted',
      'replayed': false,
      'plate_no': 'N77CD',
      'use_date': useDate,
      'area_name': 'Kabupaten Malang',
      'price': 2000,
      'qr': qr,
    };
