import '../core/format.dart';
import 'payment_orders.dart';

/// Model balasan API pengguna. Acuan: `api/openapi.yaml` 0.15.0 di repo PARK-ON-BACKEND.
enum VehicleType {
  motor('motor', 'Motor'),
  mobil('mobil', 'Mobil'),
  trukBus('truk_bus', 'Truk/Bus');

  const VehicleType(this.code, this.label);

  final String code;
  final String label;

  static VehicleType? tryParse(Object? code) {
    for (final t in values) {
      if (t.code == code) return t;
    }
    return null;
  }
}

/// Kartu RFID yang menunjuk ke satu plat. Nomornya hanya 4 karakter terakhir.
class OwnedCard {
  const OwnedCard({required this.id, required this.suffix, required this.status, this.assignedAt});

  factory OwnedCard.fromJson(Map<String, dynamic> j) => OwnedCard(
        id: j['id'] as String,
        suffix: j['uid_suffix'] as String,
        status: j['status'] as String,
        assignedAt: DateTime.tryParse(j['assigned_at'] as String? ?? '')?.toLocal(),
      );

  final String id;
  final String suffix;

  /// assigned | blocked | lost
  final String status;
  final DateTime? assignedAt;

  bool get isActive => status == 'assigned';
}

class OwnedVehicle {
  const OwnedVehicle({
    required this.id,
    required this.plateNo,
    required this.type,
    required this.balance,
    required this.qrActive,
    required this.cards,
    required this.maxCards,
  });

  factory OwnedVehicle.fromJson(Map<String, dynamic> j) => OwnedVehicle(
        id: j['id'] as String,
        plateNo: j['plate_no'] as String,
        type: VehicleType.tryParse(j['vehicle_type']),
        balance: j['balance'] as int,
        qrActive: j['qr_active'] as bool,
        maxCards: j['max_cards'] as int,
        cards: [for (final c in j['cards'] as List) OwnedCard.fromJson(c as Map<String, dynamic>)],
      );

  final String id;
  final String plateNo;
  final VehicleType? type;
  final int balance;
  final bool qrActive;
  final List<OwnedCard> cards;
  final int maxCards;

  String get plate => formatPlate(plateNo);
  int get activeCards => cards.where((c) => c.isActive).length;
}

/// Nomor HP (disamarkan server) dan kendaraan miliknya.
class Account {
  const Account({required this.phone, required this.vehicles});

  factory Account.fromJson(Map<String, dynamic> j) => Account(
        phone: j['phone'] as String,
        vehicles: [for (final v in j['vehicles'] as List) OwnedVehicle.fromJson(v as Map<String, dynamic>)],
      );

  final String phone;
  final List<OwnedVehicle> vehicles;

  OwnedVehicle? vehicle(String id) {
    for (final v in vehicles) {
      if (v.id == id) return v;
    }
    return null;
  }
}

/// Lokasi parkir yang menjual karcis.
class ParkingLocation {
  const ParkingLocation({required this.id, required this.name, required this.areaName, required this.tenantName});

  factory ParkingLocation.fromJson(Map<String, dynamic> j) => ParkingLocation(
        id: j['id'] as String,
        name: j['name'] as String,
        areaName: j['area_name'] as String,
        tenantName: j['tenant_name'] as String,
      );

  final String id;
  final String name;
  final String areaName;
  final String tenantName;
}

class TicketQuote {
  const TicketQuote({required this.outcome, this.price, this.areaName});

  factory TicketQuote.fromJson(Map<String, dynamic> j) => TicketQuote(
        outcome: j['outcome'] as String,
        price: j['price'] as int?,
        areaName: j['area_name'] as String?,
      );

  final String outcome;
  final int? price;
  final String? areaName;

  bool get accepted => outcome == 'accepted' && price != null;
}

/// Pesan untuk `outcome` selain `accepted` dari harga atau pembelian karcis.
String ticketOutcomeText(String outcome) => switch (outcome) {
      'location_inactive' => 'Lokasi ini sedang tidak aktif. Pilih lokasi lain.',
      'location_no_area' => 'Lokasi ini belum bisa menjual karcis. Pilih lokasi lain.',
      'tariff_not_configured' => 'Tarif untuk jenis kendaraan ini belum diatur di lokasi ini.',
      'tariff_unsupported' => 'Karcis harian tidak tersedia untuk tarif di lokasi ini.',
      'payment_unavailable' => 'Pembayaran online belum tersedia. Silakan beli karcis ke petugas parkir.',
      'payment_failed' || 'payment_expired' => 'Pembayaran tidak berhasil. Tekan bayar sekali lagi.',
      _ => 'Karcis tidak bisa dijual saat ini. Coba lagi nanti.',
    };

/// Karcis yang dibeli di HP ini. [qr] adalah bukti karcis itu sendiri dan tidak bisa diterbitkan ulang.
class SavedTicket {
  const SavedTicket({required this.qr, required this.plateNo, required this.useDate, this.areaName, this.type});

  factory SavedTicket.fromJson(Map<String, dynamic> j) => SavedTicket(
        qr: j['qr'] as String,
        plateNo: j['plate_no'] as String,
        useDate: DateTime.parse(j['use_date'] as String),
        areaName: j['area_name'] as String?,
        type: VehicleType.tryParse(j['vehicle_type']),
      );

  final String qr;
  final String plateNo;

  /// Tanggal kalender pemakaian.
  final DateTime useDate;
  final String? areaName;
  final VehicleType? type;

  String get plate => formatPlate(plateNo);

  Map<String, dynamic> toJson() => {
        'qr': qr,
        'plate_no': plateNo,
        'use_date': isoDate(useDate),
        'area_name': areaName,
        'vehicle_type': type?.code,
      };
}

/// Status karcis dari server.
class TicketStatus {
  const TicketStatus({
    required this.state,
    required this.validFrom,
    required this.validUntil,
    required this.useDate,
    this.parkedLocationName,
  });

  factory TicketStatus.fromJson(Map<String, dynamic> j) => TicketStatus(
        state: j['state'] as String,
        validFrom: DateTime.parse(j['valid_from'] as String),
        validUntil: DateTime.parse(j['valid_until'] as String),
        useDate: DateTime.parse(j['use_date'] as String),
        parkedLocationName: j['parked_location_name'] as String?,
      );

  /// unused | used | forfeited | expired | void
  final String state;
  final DateTime validFrom;
  final DateTime validUntil;
  final DateTime useDate;

  /// Lokasi tempat kendaraan masih tercatat parkir (belum checkout).
  final String? parkedLocationName;
}

class TopupResult {
  const TopupResult({required this.amount, required this.balance, required this.status, this.plateNo, this.payment});

  factory TopupResult.fromJson(Map<String, dynamic> j) {
    final qr = j['qr_string'] as String?;
    return TopupResult(
      amount: j['amount'] as int,
      balance: j['balance'] as int,
      status: PaymentStatus.parse(j['status']),
      plateNo: j['plate_no'] as String?,
      payment: qr == null
          ? null
          : QrisPayment(
              id: j['payment_id'] as String,
              amount: j['amount'] as int,
              qrString: qr,
              qrUrl: j['qr_url'] as String?,
              expiresAt: DateTime.tryParse(j['expires_at'] as String? ?? '')?.toLocal(),
            ),
    );
  }

  final int amount;

  /// Baru bertambah setelah [status] paid.
  final int balance;
  final PaymentStatus status;
  final String? plateNo;

  /// QRIS yang harus dibayar, hanya saat [status] pending.
  final QrisPayment? payment;
}

/// Saldo dari `POST /v1/public/balance`.
class CardBalance {
  const CardBalance({required this.plate, required this.balance, this.type});

  factory CardBalance.fromJson(Map<String, dynamic> j) => CardBalance(
        plate: formatPlate(j['plate_no'] as String),
        balance: j['balance'] as int,
        type: VehicleType.tryParse(j['vehicle_type']),
      );

  final String plate;
  final int balance;
  final VehicleType? type;
}

const topupMin = 10000;
const topupMax = 2000000;
const topupPresets = [20000, 50000, 100000, 200000];
