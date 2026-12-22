import 'package:flutter/services.dart';

/// Satu kejadian dari pembaca kartu.
sealed class CardEvent {
  const CardEvent();

  /// Terjemahkan event dari `MainActivity.kt` / `AppDelegate.swift`. Null jika tidak dikenal.
  static CardEvent? parse(Object? event) {
    if (event is! Map) return null;
    if (event['status'] case final String s) {
      return CardStatus(NfcStatus.values.asNameMap()[s] ?? NfcStatus.unsupported);
    }
    if (event['uid'] case final String uid) return _read(uid, event['type'] as String? ?? 'other');
    return null;
  }

  static CardEvent _read(String raw, String type) {
    final uid = raw.toUpperCase();
    // Tipe B (mis. e-KTP) tidak menjamin nomor yang tetap. Nomor 4 byte berawalan 08 adalah nomor acak
    // (ISO 14443-3): HP lain, jam tangan, dan sebagian kartu bank.
    if ((type != 'A' && type != 'V') || (uid.length == 8 && uid.startsWith('08'))) {
      return const CardRejected('Ini bukan kartu Park-On. Tempelkan kartu Park-On Anda.');
    }
    if (!RegExp(r'^([0-9A-F]{8}|[0-9A-F]{14}|[0-9A-F]{16}|[0-9A-F]{20})$').hasMatch(uid)) {
      return const CardRejected('Kartu belum terbaca. Tempelkan lagi.');
    }
    return CardFound(uid);
  }
}

enum NfcStatus {
  /// Siap: kartu tinggal ditempelkan (Android).
  on,

  /// NFC dimatikan di pengaturan HP.
  off,

  /// iPhone: pembacaan harus dimulai dari tombol, lalu iOS menampilkan jendelanya sendiri.
  idle,

  /// HP tidak punya NFC.
  unsupported,
}

class CardStatus extends CardEvent {
  const CardStatus(this.status);

  final NfcStatus status;
}

class CardFound extends CardEvent {
  const CardFound(this.uid);

  final String uid;
}

class CardRejected extends CardEvent {
  const CardRejected(this.message);

  final String message;
}

/// NFC bawaan HP. Dipisah supaya layar bisa diuji tanpa perangkat.
abstract interface class CardReader {
  /// Pembaca aktif selama stream ini didengarkan.
  Stream<CardEvent> events();

  /// Mulai membaca satu kartu (hanya untuk [NfcStatus.idle]).
  Future<void> start();

  Future<void> openSettings();
}

class PlatformCardReader implements CardReader {
  static const _events = EventChannel('id.parkon/nfc/events');
  static const _methods = MethodChannel('id.parkon/nfc');

  @override
  Stream<CardEvent> events() =>
      _events.receiveBroadcastStream().map(CardEvent.parse).where((e) => e != null).cast<CardEvent>();

  @override
  Future<void> start() => _methods.invokeMethod<void>('start');

  @override
  Future<void> openSettings() => _methods.invokeMethod<void>('openSettings');
}
