import '../core/format.dart';
import 'payment_orders.dart';

/// Model balasan API pengguna. Acuan: `api/openapi.yaml` 0.18.0 di repo PARK-ON-BACKEND.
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

/// Kartu RFID yang memotong saldo sebuah [Wallet]. Nomornya hanya 4 karakter terakhir.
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

/// Orang yang memakai satu saldo bersama. Email selain milik sendiri disamarkan server.
class WalletMember {
  const WalletMember({required this.id, required this.email, required this.isOwner, required this.isYou});

  factory WalletMember.fromJson(Map<String, dynamic> j) => WalletMember(
        id: j['id'] as String,
        email: j['email'] as String? ?? '',
        isOwner: j['role'] == 'owner',
        isYou: j['is_you'] as bool,
      );

  final String id;
  final String email;
  final bool isOwner;
  final bool isYou;
}

/// Parkir terakhir satu saldo atau satu karcis (schema LastSession).
class ParkingSession {
  const ParkingSession({
    required this.id,
    required this.status,
    required this.locationName,
    required this.startedAt,
    this.endedAt,
    this.charged = 0,
    this.refunded = 0,
  });

  /// Null jika belum pernah parkir, atau server belum mengirim datanya (versi lama).
  static ParkingSession? tryParse(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    return ParkingSession(
      id: json['id'] as String,
      status: json['status'] as String,
      locationName: json['location_name'] as String,
      startedAt: DateTime.parse(json['started_at'] as String).toLocal(),
      endedAt: DateTime.tryParse(json['ended_at'] as String? ?? '')?.toLocal(),
      charged: json['charged_amount'] as int,
      refunded: json['refunded_amount'] as int,
    );
  }

  final String id;

  /// active | closed | auto_closed | not_checked_out | corrected
  final String status;
  final String locationName;
  final DateTime startedAt;
  final DateTime? endedAt;

  /// Rupiah yang dipotong saat masuk.
  final int charged;

  /// Rupiah yang dikembalikan saat keluar.
  final int refunded;

  bool get isActive => status == 'active';

  /// Petugas mencatat kendaraan keluar.
  bool get isClosed => status == 'closed' && endedAt != null;
}

/// Satu saldo untuk satu kendaraan (schema UserWallet). Plat yang sama bisa punya beberapa saldo terpisah,
/// masing-masing milik akun atau kartu yang berbeda.
class Wallet {
  const Wallet({
    required this.id,
    required this.plateNo,
    required this.type,
    required this.active,
    required this.balance,
    required this.isOwner,
    required this.memberId,
    required this.qrActive,
    required this.cards,
    required this.maxCards,
    required this.members,
    required this.maxMembers,
    this.session,
  });

  factory Wallet.fromJson(Map<String, dynamic> j) => Wallet(
        id: j['id'] as String,
        plateNo: j['plate_no'] as String,
        type: VehicleType.tryParse(j['vehicle_type']),
        active: j['active'] as bool,
        balance: j['balance'] as int,
        isOwner: j['role'] == 'owner',
        memberId: j['member_id'] as String,
        qrActive: j['qr_active'] as bool,
        maxCards: j['max_cards'] as int,
        cards: [for (final c in j['cards'] as List) OwnedCard.fromJson(c as Map<String, dynamic>)],
        maxMembers: j['max_members'] as int,
        members: [for (final m in j['members'] as List) WalletMember.fromJson(m as Map<String, dynamic>)],
        session: ParkingSession.tryParse(j['last_session']),
      );

  final String id;
  final String plateNo;
  final VehicleType? type;

  /// False jika kendaraannya dinonaktifkan Park-On.
  final bool active;
  final int balance;

  /// Pemilik saldo: boleh mengundang, mengeluarkan anggota, dan memblokir kartu.
  final bool isOwner;

  /// Keanggotaan pengguna ini, untuk keluar dari saldo bersama.
  final String memberId;

  /// QR milik pengguna ini. Setiap anggota punya QR sendiri.
  final bool qrActive;
  final List<OwnedCard> cards;
  final int maxCards;
  final List<WalletMember> members;
  final int maxMembers;

  /// Parkir terakhir memakai saldo ini.
  final ParkingSession? session;

  String get plate => formatPlate(plateNo);
  int get activeCards => cards.where((c) => c.isActive).length;
}

/// Akun pengguna dan semua saldonya.
class Account {
  const Account({required this.email, required this.phone, required this.wallets});

  factory Account.fromJson(Map<String, dynamic> j) => Account(
        email: j['email'] as String,
        phone: j['phone'] as String?,
        wallets: [for (final w in j['wallets'] as List) Wallet.fromJson(w as Map<String, dynamic>)],
      );

  /// Disamarkan server.
  final String email;

  /// Disamarkan server. Null jika belum diisi.
  final String? phone;
  final List<Wallet> wallets;

  Wallet? wallet(String id) {
    for (final w in wallets) {
      if (w.id == id) return w;
    }
    return null;
  }
}

/// Kode undangan untuk memakai satu saldo bersama. Sekali pakai.
class Invitation {
  const Invitation({required this.code, required this.expiresAt});

  factory Invitation.fromJson(Map<String, dynamic> j) =>
      Invitation(code: j['code'] as String, expiresAt: DateTime.parse(j['expires_at'] as String).toLocal());

  final String code;
  final DateTime expiresAt;
}

/// Isi QR kendaraan selalu berawalan ini, jadi QR lain ditolak tanpa bertanya ke server.
bool isVehicleQr(String text) => text.startsWith('PV1.');

/// QRIS (standar EMV) selalu diawali penanda format ini.
bool isQris(String text) => text.startsWith('000201');

/// Lokasi parkir yang menjual karcis.
class ParkingLocation {
  const ParkingLocation({
    required this.id,
    required this.name,
    required this.areaName,
    required this.tenantName,
    this.kind,
    this.lat,
    this.lng,
  });

  factory ParkingLocation.fromJson(Map<String, dynamic> j) => ParkingLocation(
        id: j['id'] as String,
        name: j['name'] as String,
        areaName: j['area_name'] as String,
        tenantName: j['tenant_name'] as String,
        kind: j['kind'] as String?,
        lat: (j['lat'] as num?)?.toDouble(),
        lng: (j['lng'] as num?)?.toDouble(),
      );

  final String id;
  final String name;
  final String areaName;
  final String tenantName;
  final String? kind;
  final double? lat;
  final double? lng;

  String? get kindLabel => switch (kind) {
        'tju' => 'Parkir tepi jalan',
        'kantong' => 'Kantong parkir',
        'gedung' => 'Gedung parkir',
        _ => null,
      };

  /// Titik lokasi di Google Maps, atau null jika admin belum mengisi koordinatnya.
  Uri? get mapsLink => lat == null || lng == null
      ? null
      : Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': '$lat,$lng'});

  bool matches(String query) =>
      '$name $areaName $tenantName'.toLowerCase().contains(query.trim().toLowerCase());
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
    this.session,
  });

  factory TicketStatus.fromJson(Map<String, dynamic> j) => TicketStatus(
        state: j['state'] as String,
        validFrom: DateTime.parse(j['valid_from'] as String),
        validUntil: DateTime.parse(j['valid_until'] as String),
        useDate: DateTime.parse(j['use_date'] as String),
        parkedLocationName: j['parked_location_name'] as String?,
        session: ParkingSession.tryParse(j['last_session']),
      );

  /// unused | used | forfeited | expired | void
  final String state;
  final DateTime validFrom;
  final DateTime validUntil;
  final DateTime useDate;

  /// Lokasi tempat kendaraan masih tercatat parkir (belum checkout).
  final String? parkedLocationName;

  /// Pemakaian terakhir karcis ini.
  final ParkingSession? session;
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
