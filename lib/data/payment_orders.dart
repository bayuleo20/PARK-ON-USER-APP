import 'dart:convert';

import '../core/secure_store.dart';

/// QRIS yang harus dibayar, dari balasan isi saldo atau beli karcis.
class QrisPayment {
  const QrisPayment({required this.id, required this.amount, required this.qrString, this.qrUrl, this.expiresAt});

  factory QrisPayment.fromJson(Map<String, dynamic> j) => QrisPayment(
        id: j['id'] as String,
        amount: j['amount'] as int,
        qrString: j['qr_string'] as String,
        qrUrl: j['qr_url'] as String?,
        expiresAt: DateTime.tryParse(j['expires_at'] as String? ?? '')?.toLocal(),
      );

  final String id;
  final int amount;
  final String qrString;

  /// Gambar QR di payment gateway.
  final String? qrUrl;
  final DateTime? expiresAt;

  /// QRIS sandbox Midtrans hanya bisa dibayar lewat simulator, bukan aplikasi bank sungguhan.
  bool get isSandbox => Uri.tryParse(qrUrl ?? '')?.host.endsWith('sandbox.midtrans.com') ?? false;

  Map<String, dynamic> toJson() => {
        'id': id,
        'amount': amount,
        'qr_string': qrString,
        'qr_url': qrUrl,
        'expires_at': expiresAt?.toUtc().toIso8601String(),
      };
}

/// Pembelian yang menunggu dibayar. [body] adalah permintaan aslinya, termasuk kunci idempoten:
/// setelah lunas, permintaan yang sama dikirim ulang untuk mengambil hasilnya.
class PaymentOrder {
  const PaymentOrder({required this.body, required this.payment, required this.plateNo});

  factory PaymentOrder.fromJson(Map<String, dynamic> j) => PaymentOrder(
        body: j['body'] as Map<String, dynamic>,
        payment: QrisPayment.fromJson(j['payment'] as Map<String, dynamic>),
        plateNo: j['plate_no'] as String,
      );

  final Map<String, dynamic> body;
  final QrisPayment payment;
  final String plateNo;

  Map<String, dynamic> toJson() => {'body': body, 'payment': payment.toJson(), 'plate_no': plateNo};
}

/// Daftar [PaymentOrder] yang disimpan di HP. Pengguna pindah ke aplikasi e-wallet saat membayar, dan HP
/// bisa menutup app ini. Tanpa catatan ini karcis atau saldo yang sudah dibayar tidak bisa diambil.
class PaymentOrders {
  PaymentOrders(this._store, this._key);

  final SecureStore _store;
  final String _key;
  List<PaymentOrder> _items = const [];

  List<PaymentOrder> get items => _items;

  Future<void> load() async {
    try {
      final raw = await _store.read(_key);
      if (raw != null) {
        _items = [for (final o in jsonDecode(raw) as List) PaymentOrder.fromJson(o as Map<String, dynamic>)];
      }
    } on Object {
      // Data rusak: mulai kosong.
    }
  }

  Future<void> add(PaymentOrder o) => _save([o, ..._items.where((x) => x.payment.id != o.payment.id)]);

  Future<void> remove(PaymentOrder o) => _save([..._items.where((x) => x.payment.id != o.payment.id)]);

  Future<void> clear() => _save(const []);

  Future<void> _save(List<PaymentOrder> items) async {
    _items = items;
    items.isEmpty
        ? await _store.delete(_key)
        : await _store.write(_key, jsonEncode([for (final o in items) o.toJson()]));
  }
}

/// Status dari `GET /v1/public/payments/{id}`. Server mencocokkannya dengan payment gateway.
enum PaymentStatus {
  pending,
  paid,
  failed,
  expired;

  /// Status yang tidak dikenal dianggap masih menunggu, supaya pesanan tidak terbuang.
  static PaymentStatus parse(Object? s) => values.asNameMap()[s] ?? pending;
}
