import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/api_exception.dart';
import '../core/api_transport.dart';
import '../core/format.dart';
import '../core/secure_store.dart';
import 'models.dart';
import 'payment_orders.dart';
import 'pending_keys.dart';

/// Karcis harian: beli, simpan di HP, dan cek status.
///
/// Karcis tidak terikat akun di backend dan tidak bisa diterbitkan ulang. Karena itu karcis tetap
/// tersimpan di HP walaupun pengguna keluar dari akun, dan bisa dibuka dari layar masuk.
class TicketController extends ChangeNotifier {
  TicketController({required this._transport, required this._store, DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  static const _kTickets = 'tickets';

  /// Karcis yang sudah lewat disimpan paling banyak sejumlah ini. Karcis yang masih berlaku tidak pernah dibuang.
  static const maxPast = 20;

  final ApiTransport _transport;
  final SecureStore _store;
  final DateTime Function() _clock;
  final _pending = PendingKeys();
  late final _orders = PaymentOrders(_store, 'ticket.orders');

  List<SavedTicket> _all = [];
  final _statuses = <String, TicketStatus>{};

  /// Karcis yang QRIS-nya belum selesai dibayar.
  List<PaymentOrder> get orders => _orders.items;

  /// Bisa dipakai hari ini atau nanti, paling dekat dulu.
  List<SavedTicket> get upcoming =>
      _all.where((t) => !_isPast(t)).toList()..sort((a, b) => a.useDate.compareTo(b.useDate));

  /// Sudah lewat tanggalnya, terbaru dulu.
  List<SavedTicket> get past => _all.where(_isPast).toList()..sort((a, b) => b.useDate.compareTo(a.useDate));

  bool _isPast(SavedTicket t) => daysBetween(_clock(), t.useDate) < 0;

  Future<void> load() async {
    try {
      final raw = await _store.read(_kTickets);
      if (raw != null) {
        _all = [for (final t in jsonDecode(raw) as List) SavedTicket.fromJson(t as Map<String, dynamic>)];
      }
    } on Object {
      // Data rusak: mulai kosong.
    }
    await _orders.load();
    notifyListeners();
  }

  Future<List<ParkingLocation>> locations() async {
    final r = await _transport.send('GET', '/v1/public/locations');
    return [for (final l in r!['items'] as List) ParkingLocation.fromJson(l as Map<String, dynamic>)];
  }

  Future<TicketQuote> quote({required String locationId, required VehicleType type, required DateTime date}) async {
    final r = await _transport.send('GET', '/v1/public/tickets/quote',
        query: {'location_id': locationId, 'vehicle_type': type.code, 'use_date': isoDate(date)});
    return TicketQuote.fromJson(r!);
  }

  /// Beli karcis. Hasilnya karcis yang sudah tersimpan di HP, atau pesanan yang harus dibayar dengan QRIS
  /// (selesaikan dengan [finish]). Melempar [TicketRefused] jika server menolak menjual.
  Future<({SavedTicket? ticket, PaymentOrder? order})> buy({
    required String locationId,
    required VehicleType type,
    required DateTime date,
    required String plate,
  }) async {
    final body = {
      'location_id': locationId,
      'plate': plate,
      'vehicle_type': type.code,
      'use_date': isoDate(date),
    };
    return _pending.run(jsonEncode(body), (key) async {
      final sent = {...body, 'ticket_id': key};
      final r = (await _transport.send('POST', '/v1/public/tickets', body: sent))!;
      final qris = r['payment_qr_string'] as String?;
      if (r['outcome'] != 'payment_pending' || qris == null) return (ticket: await _saveTicket(sent, r), order: null);
      final order = PaymentOrder(
        body: sent,
        plateNo: r['plate_no'] as String? ?? plate,
        payment: QrisPayment(
          id: r['payment_id'] as String,
          amount: r['price'] as int,
          qrString: qris,
          qrUrl: r['payment_qr_url'] as String?,
          expiresAt: DateTime.tryParse(r['payment_expires_at'] as String? ?? '')?.toLocal(),
        ),
      );
      await _orders.add(order);
      notifyListeners();
      return (ticket: null, order: order);
    });
  }

  /// Ambil karcis dari pesanan yang sudah lunas. Aman diulang: server membalas karcis yang sama.
  Future<SavedTicket> finish(PaymentOrder order) async {
    final ticket = await _saveTicket(
      order.body,
      (await _transport.send('POST', '/v1/public/tickets', body: order.body))!,
    );
    await discard(order);
    return ticket;
  }

  /// Pesanan dibatalkan, gagal, atau kedaluwarsa.
  Future<void> discard(PaymentOrder order) async {
    await _orders.remove(order);
    notifyListeners();
  }

  /// Ambil karcis yang dibayar saat app tertutup, dan buang pesanan yang sudah tidak berlaku.
  Future<void> syncOrders() async {
    for (final o in orders) {
      try {
        switch (await paymentStatus(o.payment.id)) {
          case PaymentStatus.paid:
            await finish(o);
          case PaymentStatus.failed || PaymentStatus.expired:
            await discard(o);
          case PaymentStatus.pending:
        }
      } on ApiFailure {
        // Pesanan tetap tersimpan dan bisa dilanjutkan dari layar.
      }
    }
  }

  /// Status pembayaran online apa pun (karcis maupun isi saldo).
  Future<PaymentStatus> paymentStatus(String paymentId) async =>
      PaymentStatus.parse((await _transport.send('GET', '/v1/public/payments/$paymentId'))!['status']);

  Future<SavedTicket> _saveTicket(Map<String, dynamic> body, Map<String, dynamic> r) async {
    final qr = r['qr'] as String?;
    if (r['outcome'] != 'accepted' || qr == null) throw TicketRefused(ticketOutcomeText(r['outcome'] as String));
    final ticket = SavedTicket(
      qr: qr,
      plateNo: r['plate_no'] as String? ?? body['plate'] as String,
      useDate: DateTime.parse(r['use_date'] as String? ?? body['use_date'] as String),
      areaName: r['area_name'] as String?,
      type: VehicleType.tryParse(body['vehicle_type']),
    );
    _all = [ticket, ..._all.where((t) => t.qr != qr)];
    final drop = past.skip(maxPast).toSet();
    _all.removeWhere(drop.contains);
    await _store.write(_kTickets, jsonEncode([for (final t in _all) t.toJson()]));
    notifyListeners();
    return ticket;
  }

  Future<TicketStatus> status(String qr) async {
    final s = TicketStatus.fromJson((await _transport.send('POST', '/v1/public/tickets/view', body: {'qr': qr}))!);
    _statuses[qr] = s;
    notifyListeners();
    return s;
  }

  /// Status terakhir yang diterima sejak app dibuka, untuk daftar karcis.
  TicketStatus? knownStatus(SavedTicket t) => _statuses[t.qr];

  /// Perbarui status karcis hari ini, supaya daftar karcis menunjukkan kendaraan yang sedang parkir.
  Future<void> refreshToday() async {
    final today = _clock();
    for (final t in upcoming.where((t) => daysBetween(today, t.useDate) == 0)) {
      try {
        await status(t.qr);
      } on ApiFailure {
        // Daftar tetap tampil tanpa status; layar karcis menampilkan sebabnya.
      }
    }
  }
}

/// Server menjawab, tetapi karcis tidak dijual (lokasi tidak aktif, tarif belum ada, dst.).
class TicketRefused extends ApiFailure {
  const TicketRefused(this.userMessage);

  @override
  final String userMessage;
}
