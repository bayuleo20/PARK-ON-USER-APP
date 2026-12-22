import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/api_exception.dart';
import '../core/api_transport.dart';
import '../core/format.dart';
import '../core/secure_store.dart';
import 'models.dart';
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

  List<SavedTicket> _all = [];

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

  /// Beli karcis lalu simpan di HP. Melempar [TicketRefused] jika server menolak menjual.
  Future<SavedTicket> buy({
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
    final r = await _pending.run(
      jsonEncode(body),
      (key) async => (await _transport.send('POST', '/v1/public/tickets', body: {...body, 'ticket_id': key}))!,
    );
    final qr = r['qr'] as String?;
    if (r['outcome'] != 'accepted' || qr == null) throw TicketRefused(ticketOutcomeText(r['outcome'] as String));
    final ticket = SavedTicket(
      qr: qr,
      plateNo: r['plate_no'] as String? ?? plate,
      useDate: DateTime.parse(r['use_date'] as String? ?? isoDate(date)),
      areaName: r['area_name'] as String?,
      type: type,
    );
    _all = [ticket, ..._all.where((t) => t.qr != qr)];
    final drop = past.skip(maxPast).toSet();
    _all.removeWhere(drop.contains);
    await _store.write(_kTickets, jsonEncode([for (final t in _all) t.toJson()]));
    notifyListeners();
    return ticket;
  }

  Future<TicketStatus> status(String qr) async =>
      TicketStatus.fromJson((await _transport.send('POST', '/v1/public/tickets/view', body: {'qr': qr}))!);
}

/// Server menjawab, tetapi karcis tidak dijual (lokasi tidak aktif, tarif belum ada, dst.).
class TicketRefused extends ApiFailure {
  const TicketRefused(this.userMessage);

  @override
  final String userMessage;
}
