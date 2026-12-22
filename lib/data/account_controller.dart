import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/api_exception.dart';
import '../core/auth_service.dart';
import '../core/secure_store.dart';
import 'models.dart';
import 'payment_orders.dart';
import 'pending_keys.dart';

/// Kendaraan milik pengguna yang masuk: saldo, kartu, QR, anggota, dan isi saldo.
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
  late final _orders = PaymentOrders(_store, 'account.topups');

  Account? account;

  /// Waktu [account] diterima dari server.
  DateTime? updatedAt;

  /// Kegagalan muat terakhir. Bila [account] terisi, yang tampil adalah data lama.
  ApiFailure? error;
  bool loading = false;

  Map<String, String> _qr = {};

  /// Isi saldo yang QRIS-nya belum selesai dibayar.
  List<PaymentOrder> get topupOrders => _orders.items;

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
    await _orders.load();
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
  String? cachedQr(String walletId) => _qr[walletId];

  /// QR yang aktif menurut server. Null jika QR sudah dimatikan (mis. dari HP lain).
  Future<String?> fetchQr(String walletId) async {
    final session = _session;
    try {
      final r = await _auth.authorized('GET', '/v1/user/wallets/$walletId/qr');
      final qr = r!['qr'] as String;
      if (session == _session) await _saveQr(walletId, qr);
      return qr;
    } on ApiException catch (e) {
      if (e.code != 'qr_not_active' && e.code != 'wallet_not_found') rethrow;
      if (session == _session) await _saveQr(walletId, null);
      return null;
    }
  }

  /// Buat QR baru. QR lama milik pengguna ini langsung ditolak petugas.
  Future<String> createQr(String walletId) async {
    final session = _session;
    final String qr;
    try {
      qr = (await _auth.authorized('POST', '/v1/user/wallets/$walletId/qr'))!['qr'] as String;
    } on NetworkException {
      // Server mungkin sudah mengganti QR, jadi salinan lama tidak boleh ditampilkan lagi.
      if (session == _session) await _saveQr(walletId, null);
      rethrow;
    }
    if (session == _session) await _saveQr(walletId, qr);
    await refresh();
    return qr;
  }

  Future<void> revokeQr(String walletId) async {
    await _auth.authorized('DELETE', '/v1/user/wallets/$walletId/qr');
    await _saveQr(walletId, null);
    await refresh();
  }

  Future<void> blockCard(String walletId, String cardId) async {
    await _auth.authorized('POST', '/v1/user/wallets/$walletId/cards/$cardId/block');
    await refresh();
  }

  /// Tambah kendaraan dengan saldo baru Rp0. QR-nya langsung aktif.
  Future<Wallet> addVehicle(String plate, VehicleType type) =>
      _wallet('/v1/user/wallets', {'plate': plate, 'vehicle_type': type.code});

  /// Hubungkan kartu RFID ke akun. [merge] true = gabungkan saldonya ke saldo plat yang sama di akun ini.
  Future<Wallet> linkCard(String cardUid, {bool merge = false}) =>
      _wallet('/v1/user/wallets/link-card', {'card_uid': cardUid, 'merge': merge});

  /// Ikut memakai saldo orang lain dengan kode undangan.
  Future<Wallet> acceptInvitation(String code) => _wallet('/v1/user/invitations/accept', {'code': code});

  Future<Wallet> _wallet(String path, Map<String, dynamic> body) async {
    final w = Wallet.fromJson((await _auth.authorized('POST', path, body: body))!);
    await refresh();
    return w;
  }

  Future<Invitation> invite(String walletId) async =>
      Invitation.fromJson((await _auth.authorized('POST', '/v1/user/wallets/$walletId/invitations'))!);

  /// Keluarkan anggota, atau keluar sendiri dari saldo bersama. QR anggota itu langsung mati.
  Future<void> removeMember(String walletId, String memberId) async {
    await _auth.authorized('DELETE', '/v1/user/wallets/$walletId/members/$memberId');
    await refresh();
    if (error == null && account?.wallet(walletId) == null) await _saveQr(walletId, null);
  }

  Future<void> setPhone(String phone) async {
    await _auth.authorized('PUT', '/v1/user/me', body: {'phone': phone});
    await refresh();
  }

  /// Isi saldo. Hasilnya saldo baru, atau pesanan yang harus dibayar dengan QRIS (selesaikan dengan
  /// [finishTopup]). Melempar [TopupFailed] jika pembayarannya tidak bisa dilanjutkan.
  Future<TopupOutcome> topup(String walletId, int amount) async {
    final session = _session;
    final done = await _pending.run('$walletId|$amount', (key) async {
      final body = {'client_txn_id': key, 'wallet_id': walletId, 'amount': amount};
      final done = topupOutcome(body, await _sendTopup(body));
      if (done.order != null && session == _session) await _orders.add(done.order!);
      return done;
    });
    done.order == null ? await refresh() : notifyListeners();
    return done;
  }

  /// Ambil saldo baru dari pesanan yang sudah lunas. Aman diulang: kunci idempotennya sama.
  Future<TopupResult> finishTopup(PaymentOrder order) async {
    final r = await _sendTopup(order.body);
    if (r.status != PaymentStatus.paid) throw const TopupFailed();
    await discardTopup(order);
    await refresh();
    return r;
  }

  /// Pesanan dibatalkan, gagal, atau kedaluwarsa.
  Future<void> discardTopup(PaymentOrder order) async {
    await _orders.remove(order);
    notifyListeners();
  }

  /// Tuntaskan isi saldo yang dibayar saat app tertutup, dan buang pesanan yang sudah tidak berlaku.
  Future<void> syncTopups() async {
    for (final o in topupOrders) {
      try {
        // Kunci idempoten sama: server hanya mencocokkan status, tidak membuat pembayaran baru.
        final r = await _sendTopup(o.body);
        if (r.status != PaymentStatus.pending) await discardTopup(o);
        if (r.status == PaymentStatus.paid) await refresh();
      } on ApiFailure {
        // Pesanan tetap tersimpan dan bisa dilanjutkan dari layar.
      }
    }
  }

  Future<TopupResult> _sendTopup(Map<String, dynamic> body) async =>
      TopupResult.fromJson((await _auth.authorized('POST', '/v1/user/topups', body: body))!);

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
    await _orders.clear();
  }

  Future<void> _saveQr(String walletId, String? qr) async {
    if (_qr[walletId] == qr) return;
    qr == null ? _qr.remove(walletId) : _qr[walletId] = qr;
    await _store.write(_kQr, jsonEncode(_qr));
  }
}

/// Saldo baru, atau pesanan yang harus dibayar dengan QRIS.
typedef TopupOutcome = ({TopupResult? result, PaymentOrder? order});

/// Arti balasan isi saldo untuk permintaan [body]. Melempar [TopupFailed] jika tidak bisa dilanjutkan.
TopupOutcome topupOutcome(Map<String, dynamic> body, TopupResult r) {
  final payment = r.payment;
  if (r.status == PaymentStatus.paid) return (result: r, order: null);
  if (r.status != PaymentStatus.pending || payment == null) throw const TopupFailed();
  return (result: null, order: PaymentOrder(body: body, payment: payment, plateNo: r.plateNo ?? ''));
}

/// Pembayaran gagal atau kedaluwarsa sebelum lunas. Percobaan berikutnya adalah pembayaran baru.
class TopupFailed extends ApiFailure {
  const TopupFailed();

  @override
  String get userMessage => 'Pembayaran tidak berhasil. Tekan bayar sekali lagi.';
}
