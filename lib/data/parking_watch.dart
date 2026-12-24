import 'dart:async';

import 'package:flutter/widgets.dart';

import 'models.dart';

/// Hasil tap petugas yang baru saja terjadi.
enum ParkingEvent { entered, left }

/// Mengenali kapan petugas mencatat masuk atau keluar, dengan membandingkan jawaban server berturut-turut.
/// Jawaban pertama hanya jadi pembanding, supaya parkir yang sudah lama tidak dirayakan sebagai "baru masuk".
class ParkingWatch {
  bool _known = false;
  ParkingSession? _last;

  ParkingEvent? update(ParkingSession? now) {
    final before = _last;
    final first = !_known;
    _known = true;
    _last = now;
    if (first || now == null) return null;
    final isNew = now.id != before?.id;
    if (isNew && now.isActive) return ParkingEvent.entered;
    if (now.isClosed && (isNew || before!.isActive)) return ParkingEvent.left;
    return null;
  }
}

/// Menjalankan [onTick] berkala selama layar terbuka dan app di depan, dan langsung saat app dibuka lagi.
class ParkingPoller {
  ParkingPoller(this.onTick) {
    _lifecycle = AppLifecycleListener(
      onHide: _stop,
      onShow: () {
        _start();
        unawaited(_tick());
      },
    );
    _start();
    // Setelah build selesai, karena onTick bisa langsung memberi tahu layar lain.
    scheduleMicrotask(() => unawaited(_tick()));
  }

  static const interval = Duration(seconds: 5);

  final Future<void> Function() onTick;
  late final AppLifecycleListener _lifecycle;
  Timer? _timer;
  bool _busy = false;
  bool _disposed = false;

  void _start() {
    _timer?.cancel();
    _timer = Timer.periodic(interval, (_) => unawaited(_tick()));
  }

  void _stop() => _timer?.cancel();

  Future<void> _tick() async {
    if (_busy || _disposed) return;
    _busy = true;
    try {
      await onTick();
    } finally {
      _busy = false;
    }
  }

  void dispose() {
    _disposed = true;
    _stop();
    _lifecycle.dispose();
  }
}
