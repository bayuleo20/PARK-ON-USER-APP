import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:park_on_user/core/api_exception.dart';
import 'package:park_on_user/core/api_transport.dart';
import 'package:park_on_user/core/auth_service.dart';
import 'package:park_on_user/core/format.dart';

import 'helpers.dart';

void main() {
  group('format', () {
    test('rupiah', () {
      expect(rupiah(0), 'Rp0');
      expect(rupiah(50000), 'Rp50.000');
      expect(rupiah(2000000), 'Rp2.000.000');
    });

    test('plat', () {
      expect(cleanPlate(' n-1234  ab '), 'N 1234 AB');
      expect(cleanPlate('n1234ab'), 'N 1234 AB');
      expect(formatPlate('N1234AB'), 'N 1234 AB');
      expect(formatPlate('B1'), 'B 1');
      expect(formatPlate('ANEH12345'), 'ANEH12345');
    });

    test('nomor HP', () {
      for (final s in ['0812-3456-7890', '812 3456 7890', '6281234567890', '+62 812 3456 7890']) {
        expect(toE164(s), '+6281234567890', reason: s);
      }
      expect(toE164(''), isNull);
      expect(toE164('0812'), isNull);
      expect(toE164('abc'), isNull);
      expect(formatPhone('+6281234567890'), '0812-3456-7890');
      expect(formatPhone('+62813****1111'), '0813-****-1111');
    });

    test('email', () {
      expect(cleanEmail(' Siti@Contoh.com '), 'siti@contoh.com');
      for (final s in ['', 'siti', 'siti@contoh', 'si ti@contoh.com', '081300001111']) {
        expect(cleanEmail(s), isNull, reason: s);
      }
    });

    test('tanggal', () {
      final now = DateTime(2026, 12, 31, 23, 59);
      expect(dayLabel(DateTime(2026, 12, 31), now), 'Hari ini');
      expect(dayLabel(DateTime(2027), now), 'Besok');
      expect(dayLabel(DateTime(2027, 1, 2), now), 'Sabtu, 2 Januari 2027');
      expect(isoDate(DateTime(2027, 1, 2)), '2027-01-02');
    });
  });

  group('sesi', () {
    test('sesi tersimpan dimuat lagi saat app dibuka', () async {
      final env = TestEnv();
      await env.login();
      final reopened = AuthService(transport: env.transport, store: env.store, clock: () => env.now);
      await reopened.load();
      expect(reopened.isLoggedIn, isTrue);
    });

    test('dua permintaan bersamaan hanya memakai refresh token satu kali', () async {
      final env = TestEnv();
      await env.login();
      env.now = env.now.add(const Duration(minutes: 20));
      await Future.wait([env.auth.authorized('GET', '/v1/user/me'), env.auth.authorized('GET', '/v1/user/me')]);
      expect(env.callsTo('POST /v1/user/refresh'), hasLength(1));
      expect(env.callsTo('GET /v1/user/me').map((r) => r.headers['Authorization']), everyElement('Bearer A2'));
    });

    test('refresh ditolak mengakhiri sesi', () async {
      final env = TestEnv();
      await env.login();
      env.on('POST /v1/user/refresh', (_) => apiError(401, 'refresh_invalid', 'sesi berakhir'));
      env.now = env.now.add(const Duration(minutes: 20));
      final ended = env.auth.sessionEnded.first;
      await expectLater(env.auth.authorized('GET', '/v1/user/me'), throwsA(isA<SessionEndedException>()));
      expect(await ended, contains('Sesi berakhir'));
      expect(env.store.values, isEmpty);
    });

    test('tanpa sinyal saat refresh tidak mengakhiri sesi', () async {
      final env = TestEnv();
      await env.login();
      env
        ..now = env.now.add(const Duration(minutes: 20))
        ..offline = true;
      await expectLater(env.auth.authorized('GET', '/v1/user/me'), throwsA(isA<NetworkException>()));
      expect(env.auth.isLoggedIn, isTrue);
    });

    test('keluar saat refresh berjalan tidak menghidupkan sesi lagi', () async {
      final env = TestEnv();
      await env.login();
      final gate = Completer<http.Response>();
      env
        ..onAsync('POST /v1/user/refresh', (_) => gate.future)
        ..now = env.now.add(const Duration(minutes: 20));
      final pending = env.auth.authorized('GET', '/v1/user/me');
      final check = expectLater(pending, throwsA(isA<SessionEndedException>()));
      await pumpEventQueue();
      await env.auth.logout();
      gate.complete(jsonResp(200, env.tokens()));
      await check;
      expect(env.auth.isLoggedIn, isFalse);
      expect(env.store.values, isEmpty);
    });
  });

  test('balasan HTML dari Wi-Fi publik dianggap gangguan jaringan', () async {
    final env = TestEnv()..on('GET /v1/user/me', (_) => http.Response('<html>masuk Wi-Fi</html>', 200));
    await expectLater(env.transport.send('GET', '/v1/user/me'), throwsA(isA<NetworkException>()));
  });

  test('pesan server dirapikan', () => expect(sentence('kartu sudah diblokir'), 'Kartu sudah diblokir.'));
}
