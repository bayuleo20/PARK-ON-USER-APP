import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/api_exception.dart';
import '../core/auth_service.dart';
import '../core/secure_store.dart';
import 'models.dart';
import 'pending_keys.dart';

/// Kendaraan milik pengguna yang masuk: saldo, kartu, QR, dan isi saldo.
///
/// Balasan terakhir dan QR disimpan terenkripsi di HP, supaya saldo dan QR tetap bisa dibuka saat
/// sinyal di lokasi parkir lemah. Semuanya dihapus saat keluar dari akun.
class AccountController extends ChangeNotifier {
  AccountController({required this._auth, required this._store, DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  static const _kAccount = 'account.me';
  static const _kQr = 'account.qr';

  final AuthService _auth;
  final SecureStore _store;
  final DateTime Function() _clock;
  final _pending = PendingKeys();

  Account? account;

  /// Waktu [account] diterima dari server.
  DateTime? updatedAt;

  /// Kegagalan muat terakhir. Bila [account] terisi, yang tampil adalah data lama.
  ApiFailure? error;
  bool loading = false;

  Map<String, String> _qr = {};

  /// Naik setiap kali sesi berganti, supaya balasan yang terlambat dari akun lama dibuang.
  int _session = 0;

  Future<void> loadCache() async {
    try {
      final raw = await _store.read(_kAccount);
      if (raw != null) {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        account = Account.fromJson(j['me'] as Map<String, dynamic>);
        updatedAt = DateTime.parse(j['at'] as String).toLocal();
      }
      final qr = await _store.read(_kQr);
      if (qr != null) _qr = (jsonDecode(qr) as Map<String, dynamic>).cast<String, String>();
    } on Object {
      // Salinan rusak: muat dari server.
    }
    notifyListeners();
  }

  Future<void> refresh() async {
    final session = _session;
    loading = true;
    notifyListeners();
    try {
      final me = (await _auth.authorized('GET', '/v1/user/me'))!;
      if (session != _session) return;
      account = Account.fromJson(me);
      updatedAt = _clock();
      error = null;
      await _store.write(_kAccount, jsonEncode({'at': updatedAt!.toUtc().toIso8601String(), 'me': me}));
    } on ApiFailure catch (e) {
      if (session == _session) error = e;
    } finally {
      if (session == _session) {
        loading = false;
        notifyListeners();
      }
    }
  }

  /// QR yang tersimpan di HP, untuk ditampilkan tanpa menunggu server.
  String? cachedQr(String vehicleId) => _qr[vehicleId];

  /// QR yang aktif menurut server. Null jika QR sudah dimatikan (mis. dari HP lain).
  Future<String?> fetchQr(String vehicleId) async {
    final session = _session;
    try {
      final r = await _auth.authorized('GET', '/v1/user/vehicles/$vehicleId/qr');
      final qr = r!['qr'] as String;
      if (session == _session) await _saveQr(vehicleId, qr);
      return qr;
    } on ApiException catch (e) {
      if (e.code != 'qr_not_active' && e.code != 'vehicle_not_found') rethrow;
      if (session == _session) await _saveQr(vehicleId, null);
      return null;
    }
  }

  /// Buat QR baru. QR lama dari plat ini langsung ditolak petugas.
  Future<String> createQr(String vehicleId) async {
    final session = _session;
    final String qr;
    try {
      qr = (await _auth.authorized('POST', '/v1/user/vehicles/$vehicleId/qr'))!['qr'] as String;
    } on NetworkException {
      // Server mungkin sudah mengganti QR, jadi salinan lama tidak boleh ditampilkan lagi.
      if (session == _session) await _saveQr(vehicleId, null);
      rethrow;
    }
    if (session == _session) await _saveQr(vehicleId, qr);
    await refresh();
    return qr;
  }

  Future<void> revokeQr(String vehicleId) async {
    await _auth.authorized('DELETE', '/v1/user/vehicles/$vehicleId/qr');
    await _saveQr(vehicleId, null);
    await refresh();
  }

  Future<void> blockCard(String vehicleId, String cardId) async {
    await _auth.authorized('POST', '/v1/user/vehicles/$vehicleId/cards/$cardId/block');
    await refresh();
  }

  Future<TopupResult> topup(String vehicleId, int amount) async {
    final result = await _pending.run('$vehicleId|$amount', (key) async {
      final r = await _auth.authorized('POST', '/v1/user/topups',
          body: {'client_txn_id': key, 'vehicle_id': vehicleId, 'amount': amount});
      return TopupResult.fromJson(r!);
    });
    await refresh();
    return result;
  }

  /// Hapus semua data akun dari HP. Karcis tidak ikut dihapus (lihat TicketController).
  Future<void> clear() async {
    _session++;
    account = null;
    updatedAt = null;
    error = null;
    loading = false;
    _qr = {};
    notifyListeners();
    await _store.delete(_kAccount);
    await _store.delete(_kQr);
  }

  Future<void> _saveQr(String vehicleId, String? qr) async {
    if (_qr[vehicleId] == qr) return;
    qr == null ? _qr.remove(vehicleId) : _qr[vehicleId] = qr;
    await _store.write(_kQr, jsonEncode(_qr));
  }
}
