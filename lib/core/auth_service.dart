import 'dart:async';
import 'dart:convert';

import 'api_exception.dart';
import 'api_transport.dart';
import 'secure_store.dart';

/// Pasangan token dari `/v1/user/otp/verify` atau `/v1/user/refresh` (schema TokenPair).
class TokenPair {
  const TokenPair({
    required this.accessToken,
    required this.accessExpiresAt,
    required this.refreshToken,
    required this.refreshExpiresAt,
  });

  factory TokenPair.fromJson(Map<String, dynamic> j) => TokenPair(
        accessToken: j['access_token'] as String,
        accessExpiresAt: DateTime.parse(j['access_expires_at'] as String),
        refreshToken: j['refresh_token'] as String,
        refreshExpiresAt: DateTime.parse(j['refresh_expires_at'] as String),
      );

  final String accessToken;
  final DateTime accessExpiresAt;
  final String refreshToken;
  final DateTime refreshExpiresAt;

  Map<String, dynamic> toJson() => {
        'access_token': accessToken,
        'access_expires_at': accessExpiresAt.toUtc().toIso8601String(),
        'refresh_token': refreshToken,
        'refresh_expires_at': refreshExpiresAt.toUtc().toIso8601String(),
      };
}

/// Balasan permintaan OTP. [devCode] hanya ada selama penyedia OTP masih dummy.
class OtpRequest {
  const OtpRequest({required this.email, this.devCode});

  final String email;
  final String? devCode;
}

/// Login OTP dan pemanggilan API dengan token pengguna.
///
/// Aturan token (backend `internal/customer`): token akses 15 menit; refresh token 30 hari dan
/// **sekali pakai**. Karena itu refresh diserialkan: semua pemanggil menunggu satu permintaan yang sama.
class AuthService {
  AuthService({required this._transport, required this._store, DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  static const _kTokens = 'session.tokens';

  /// Token akses diperbarui jika sisa umurnya kurang dari ini.
  static const refreshMargin = Duration(seconds: 30);

  final ApiTransport _transport;
  final SecureStore _store;
  final DateTime Function() _clock;
  final _ended = StreamController<String?>.broadcast();

  TokenPair? _tokens;
  Future<void>? _refreshing;

  /// Sesi berakhir. Isinya pesan untuk layar masuk, atau null jika pengguna keluar sendiri.
  Stream<String?> get sessionEnded => _ended.stream;
  bool get isLoggedIn => _tokens != null;

  /// Muat sesi tersimpan saat app dibuka.
  Future<void> load() async {
    try {
      final raw = await _store.read(_kTokens);
      if (raw == null) return;
      final t = TokenPair.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      if (t.refreshExpiresAt.isAfter(_clock())) {
        _tokens = t;
        return;
      }
    } on Object {
      // Data rusak atau tidak bisa dibuka: anggap belum masuk.
    }
    await _store.delete(_kTokens);
  }

  Future<OtpRequest> requestOtp(String email) async {
    final r = await _transport.send('POST', '/v1/user/otp/request', body: {'email': email});
    return OtpRequest(email: email, devCode: r?['dev_code'] as String?);
  }

  /// [phone] hanya dicatat di akun, tidak dipakai untuk masuk.
  Future<void> verifyOtp({required String email, required String code, String? phone}) async {
    final r = await _transport.send('POST', '/v1/user/otp/verify', body: {'email': email, 'code': code, 'phone': ?phone});
    await _save(TokenPair.fromJson(r!));
  }

  /// Panggil endpoint `/v1/user`. Token diperbarui otomatis.
  Future<Map<String, dynamic>?> authorized(String method, String path, {Object? body}) async {
    if (!_require().accessExpiresAt.isAfter(_clock().add(refreshMargin))) {
      await _refresh(_require().accessToken);
    }
    final token = _require().accessToken;
    try {
      return await _transport.send(method, path, body: body, accessToken: token);
    } on ApiException catch (e) {
      if (e.statusCode != 401) rethrow;
      // Token ditolak (mis. jam HP salah): refresh sekali, lalu ulangi.
      await _refresh(token);
      return _transport.send(method, path, body: body, accessToken: _require().accessToken);
    }
  }

  /// Hapus sesi di HP dulu, lalu cabut refresh token di server bila ada jaringan.
  Future<void> logout() async {
    final t = _tokens;
    await _end(null);
    if (t == null) return;
    try {
      await _transport.send('POST', '/v1/user/logout', body: {'refresh_token': t.refreshToken});
    } on ApiFailure {
      // Tanpa sinyal: refresh token di server habis sendiri dalam 30 hari.
    }
  }

  TokenPair _require() => _tokens ?? (throw const SessionEndedException('Silakan masuk lagi.'));

  /// Jika token akses sudah berganti sejak [stale] dipakai, pemanggil lain sudah me-refresh.
  Future<void> _refresh(String stale) {
    final running = _refreshing;
    if (running != null) return running;
    final current = _require();
    if (current.accessToken != stale) return Future.value();
    return _refreshing = _doRefresh(current).whenComplete(() => _refreshing = null);
  }

  Future<void> _doRefresh(TokenPair current) async {
    try {
      final r = await _transport.send('POST', '/v1/user/refresh', body: {'refresh_token': current.refreshToken});
      // Pengguna keluar saat refresh berjalan: jangan hidupkan sesi lagi.
      if (!identical(_tokens, current)) return;
      await _save(TokenPair.fromJson(r!));
    } on ApiException catch (e) {
      if (e.statusCode != 401 && e.statusCode != 403) rethrow;
      const message = 'Sesi berakhir. Silakan masuk lagi.';
      if (identical(_tokens, current)) await _end(message);
      throw const SessionEndedException(message);
    }
  }

  Future<void> _save(TokenPair t) async {
    _tokens = t;
    await _store.write(_kTokens, jsonEncode(t.toJson()));
  }

  Future<void> _end(String? message) async {
    _tokens = null;
    await _store.delete(_kTokens);
    _ended.add(message);
  }
}
