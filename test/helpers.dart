import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart' show BuildContext, Size;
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
import 'package:park_on_user/data/card_controller.dart';
import 'package:park_on_user/data/intro_seen.dart';
import 'package:park_on_user/data/ticket_controller.dart';
import 'package:park_on_user/device/card_reader.dart';
import 'package:park_on_user/device/qr_tools.dart';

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
    on('GET /v1/user/wallets/v1/qr', (_) => jsonResp(200, qrBody('PV1.lama')));
  }

  DateTime now = DateTime(2026, 12, 22, 9);
  bool offline = false;
  final store = MemorySecureStore();
  final calls = <http.Request>[];
  final _handlers = <String, Handler>{};
  int _issued = 0;

  Map<String, dynamic> me = meJson([walletJson()]);
  final cardReader = FakeCardReader();
  final qrTools = FakeQrTools();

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
  late final cards = CardController(transport: transport, store: store);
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

  Future<void> login() => auth.verifyOtp(email: 'siti@contoh.com', code: '123456');

  /// [introSeen] false = slide pengenalan mengikuti isi [store], seperti di HP yang baru memasang app.
  Future<void> pumpApp(WidgetTester tester, {bool introSeen = true}) async {
    if (introSeen) store.values['intro.seen'] = '1';
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(Services(
      config: AppConfig(apiBaseUrl: Uri.parse('http://test.local')),
      auth: auth,
      account: account,
      tickets: tickets,
      cards: cards,
      introSeen: IntroSeen(store),
      cardReader: cardReader,
      qrTools: qrTools,
      clock: () => now,
      child: const ParkOnUserApp(),
    ));
    await tester.pumpAndSettle();
  }
}

/// NFC palsu: [emit] sama dengan event dari kode native.
class FakeCardReader implements CardReader {
  final _events = StreamController<Object?>.broadcast();
  String status = 'on';
  int started = 0;
  int settingsOpened = 0;

  void emit(Object? event) => _events.add(event);
  void tapCard(String uid) => emit({'uid': uid, 'type': 'A'});
  bool get isListening => _events.hasListener;

  @override
  Stream<CardEvent> events() {
    scheduleMicrotask(() => emit({'status': status}));
    return _events.stream.map(CardEvent.parse).where((e) => e != null).cast<CardEvent>();
  }

  @override
  Future<void> start() async => started++;

  @override
  Future<void> openSettings() async => settingsOpened++;
}

class FakeQrTools implements QrTools {
  String? camera;
  String? gallery;
  final shared = <String>[];

  @override
  Future<String?> scan(BuildContext context) async => camera;

  @override
  Future<String?> fromGallery() async => gallery ?? (throw const QrToolsFailure('Tidak ada QR yang terbaca.'));

  Uint8List? image;

  @override
  Future<void> shareImage({required Uint8List png, required String name}) async {
    image = png;
    shared.add(name);
  }

  final saved = <String>[];
  String? saveError;

  @override
  Future<void> saveImage({required Uint8List png, required String name}) async {
    if (saveError case final e?) throw QrToolsFailure(e);
    image = png;
    saved.add(name);
  }

  @override
  Future<void> shareText(String text) async => shared.add(text);
}

Map<String, dynamic> meJson(List<Map<String, dynamic>> wallets, {String? phone = '+62813****1111'}) =>
    {'email': 's***@contoh.com', 'phone': phone, 'wallets': wallets};

Map<String, dynamic> memberJson(String id, {bool owner = false, bool you = false}) => {
      'id': id,
      'email': '$id***@contoh.com',
      'role': owner ? 'owner' : 'member',
      'is_you': you,
      'joined_at': '2026-12-21T03:00:00Z',
    };

Map<String, dynamic> walletJson({
  int balance = 50000,
  bool qrActive = true,
  String cardStatus = 'assigned',
  bool owner = true,
  List<Map<String, dynamic>>? members,
  Map<String, dynamic>? session,
}) =>
    {
      'id': 'v1',
      'active': true,
      'role': owner ? 'owner' : 'member',
      'member_id': 'm1',
      'max_members': 10,
      'members': members ?? [memberJson('m1', owner: true, you: true)],
      'plate_no': 'N1234AB',
      'vehicle_type': 'motor',
      'balance': balance,
      'qr_active': qrActive,
      'last_session': session,
      'max_cards': 3,
      'cards': [
        {'id': 'c1', 'uid_suffix': '9F3A', 'status': cardStatus, 'assigned_at': '2026-12-21T03:00:00Z'},
      ],
    };

Map<String, dynamic> qrBody(String qr) => {'wallet_id': 'v1', 'plate_no': 'N1234AB', 'qr': qr, 'qr_version': 1};

Map<String, dynamic> ticketJson({String qr = 'https://contoh.id/karcis#PO1.abc', String useDate = '2026-12-22'}) => {
      'outcome': 'accepted',
      'replayed': false,
      'plate_no': 'N77CD',
      'use_date': useDate,
      'area_name': 'Kabupaten Malang',
      'price': 2000,
      'qr': qr,
    };

const _qris = '00020101021226QRIS.CONTOH';
const sandboxUrl = 'https://api.sandbox.midtrans.com/v2/qris/x/qr-code';

Map<String, dynamic> topupJson(String status, {int balance = 50000}) => {
      'payment_id': 'p1',
      'status': status,
      'plate_no': 'N1234AB',
      'amount': 50000,
      'balance': balance,
      if (status == 'pending') ...{'qr_string': _qris, 'qr_url': sandboxUrl, 'expires_at': '2026-12-22T02:15:00Z'},
    };

Map<String, dynamic> ticketPendingJson() => {
      'outcome': 'payment_pending',
      'replayed': false,
      'plate_no': 'N77CD',
      'use_date': '2026-12-22',
      'area_name': 'Kabupaten Malang',
      'price': 2000,
      'payment_id': 'p2',
      'payment_qr_string': _qris,
      'payment_qr_url': sandboxUrl,
      'payment_expires_at': '2026-12-22T02:15:00Z',
    };

/// Backend dengan payment gateway: hasil baru terbit setelah [status] menjadi `paid`.
class FakeGateway {
  FakeGateway(TestEnv env) {
    env
      ..on('POST /v1/user/topups', (_) => jsonResp(200, topupJson(status, balance: status == 'paid' ? 100000 : 50000)))
      ..on('POST /v1/public/topups', (_) => jsonResp(200, topupJson(status, balance: status == 'paid' ? 100000 : 50000)))
      ..on('POST /v1/public/tickets', (_) => jsonResp(200, status == 'paid' ? ticketJson() : ticketPendingJson()))
      ..on('GET /v1/public/payments/p1', (_) => jsonResp(200, {'payment_id': 'p1', 'status': status}))
      ..on('GET /v1/public/payments/p2', (_) => jsonResp(200, {'payment_id': 'p2', 'status': status}));
  }

  String status = 'pending';
}

/// Sesi parkir masuk pukul 09.00; [ended] = petugas sudah mencatat keluar pukul 10.20.
Map<String, dynamic> sessionJson({String id = 's1', bool ended = false, int charged = 2000}) => {
      'id': id,
      'status': ended ? 'closed' : 'active',
      'location_name': 'Pasar Kepanjen',
      'started_at': DateTime(2026, 12, 22, 9).toUtc().toIso8601String(),
      'ended_at': ended ? DateTime(2026, 12, 22, 10, 20).toUtc().toIso8601String() : null,
      'charged_amount': charged,
      'refunded_amount': 0,
    };

Map<String, dynamic> ticketViewJson({Map<String, dynamic>? session}) => {
      'plate_no': 'N77CD',
      'vehicle_type': 'motor',
      'use_date': '2026-12-22',
      'valid_from': DateTime(2026, 12, 22).toUtc().toIso8601String(),
      'valid_until': DateTime(2026, 12, 23).toUtc().toIso8601String(),
      'area_name': 'Kabupaten Malang',
      'state': session == null ? 'unused' : 'used',
      'parked_location_name': session?['status'] == 'active' ? session!['location_name'] : null,
      'last_session': session,
    };
