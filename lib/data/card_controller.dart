import 'package:flutter/foundation.dart';

import '../core/api_exception.dart';
import '../core/api_transport.dart';
import '../core/secure_store.dart';
import 'account_controller.dart';
import 'models.dart';
import 'payment_orders.dart';
import 'pending_keys.dart';

/// Bukti memegang kartu atau QR, untuk cek dan isi saldo tanpa masuk. [body] dikirim apa adanya ke server.
class CardProof {
  /// Kartu yang ditempelkan ke HP.
  CardProof.card(String uid) : body = {'card_uid': uid};

  /// QR kendaraan yang dipindai atau diunggah.
  CardProof.qr(String qr) : body = {'qr': qr};

  /// Cadangan untuk HP tanpa NFC: plat dan 4 karakter terakhir nomor kartu.
  CardProof.plate(String plate, String suffix) : body = {'plate': plate, 'card_suffix': suffix};

  CardProof.of(PaymentOrder order)
      : body = {
          for (final k in const ['card_uid', 'qr', 'plate', 'card_suffix'])
            if (order.body[k] case final String v) k: v,
        };

  final Map<String, String> body;
}

/// Saldo dan isi saldo pemilik kartu tanpa akun (`/v1/public`), sama dengan web pengguna.
class CardController extends ChangeNotifier {
  CardController({required this._transport, required this._store});

  final ApiTransport _transport;
  final SecureStore _store;
  final _pending = PendingKeys();
  late final _orders = PaymentOrders(_store, 'card.topups');

  /// Isi saldo yang QRIS-nya belum selesai dibayar.
  List<PaymentOrder> get orders => _orders.items;

  Future<void> load() async {
    await _orders.load();
    notifyListeners();
  }

  Future<CardBalance> balance(CardProof card) async => CardBalance.fromJson(
      (await _transport.send('POST', '/v1/public/balance', body: card.body))!);

  /// Lihat [AccountController.topup].
  Future<TopupOutcome> topup(CardProof card, int amount) =>
      _pending.run('${card.body.values.join('|')}|$amount', (key) async {
        final body = {'client_txn_id': key, ...card.body, 'amount': amount};
        final done = topupOutcome(body, await _send(body));
        if (done.order != null) {
          await _orders.add(done.order!);
          notifyListeners();
        }
        return done;
      });

  /// Ambil saldo baru dari pesanan yang sudah lunas. Aman diulang: kunci idempotennya sama.
  Future<TopupResult> finish(PaymentOrder order) async {
    final r = await _send(order.body);
    if (r.status != PaymentStatus.paid) throw const TopupFailed();
    await discard(order);
    return r;
  }

  /// Pesanan dibatalkan, gagal, atau kedaluwarsa.
  Future<void> discard(PaymentOrder order) async {
    await _orders.remove(order);
    notifyListeners();
  }

  /// Tuntaskan isi saldo yang dibayar saat app tertutup, dan buang pesanan yang sudah tidak berlaku.
  Future<void> syncOrders() async {
    for (final o in orders) {
      try {
        if ((await _send(o.body)).status != PaymentStatus.pending) await discard(o);
      } on ApiFailure {
        // Pesanan tetap tersimpan dan bisa dilanjutkan dari layar.
      }
    }
  }

  Future<TopupResult> _send(Map<String, dynamic> body) async =>
      TopupResult.fromJson((await _transport.send('POST', '/v1/public/topups', body: body))!);
}
