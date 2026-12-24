import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../data/models.dart';
import '../data/parking_watch.dart';
import 'services.dart';
import 'theme.dart';
import 'widgets.dart';

// Warna status parkir sama dengan app jukir: hijau = masuk dan sedang parkir, biru = sudah keluar.

/// "pukul 09.12", dengan tanggal jika bukan hari ini.
String _at(DateTime t, DateTime now) =>
    daysBetween(t, now) == 0 ? 'pukul ${clockTime(t)}' : '${shortDate(t)} pukul ${clockTime(t)}';

/// Keadaan parkir terakhir: sedang parkir, atau sudah keluar hari ini. Kosong jika tidak ada yang perlu
/// ditampilkan. [showCharge] false untuk karcis, karena karcis tidak memotong saldo.
class ParkingPanel extends StatelessWidget {
  const ParkingPanel(this.session, {super.key, this.showCharge = true});

  final ParkingSession session;
  final bool showCharge;

  /// Parkir yang sudah selesai hanya ditampilkan di hari yang sama.
  static bool isRelevant(ParkingSession? s, DateTime now) =>
      s != null && (s.isActive || (s.endedAt != null && daysBetween(s.endedAt!, now) == 0));

  @override
  Widget build(BuildContext context) {
    final now = Services.of(context).clock();
    final s = session;
    if (!s.isActive) {
      return s.isClosed
          ? StatusBanner(
              tone: Tone.info,
              title: 'Sudah keluar',
              text: '${s.locationName}, ${_at(s.endedAt!, now)}',
            )
          : StatusBanner(
              tone: Tone.warning,
              title: 'Keluar tidak tercatat',
              text: 'Parkir di ${s.locationName} ditutup tanpa dicatat petugas.',
            );
    }
    const style = TextStyle(color: Colors.white, fontSize: 16, height: 1.35);
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: ParkOnColors.success, borderRadius: BorderRadius.circular(14)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            const Icon(Icons.place_outlined, color: Colors.white, size: 32),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text('Sedang parkir', style: style.copyWith(fontSize: 20, fontWeight: FontWeight.w700)),
                  Text(s.locationName, style: style.copyWith(fontWeight: FontWeight.w600)),
                  Text('Masuk ${_at(s.startedAt, now)}', style: style),
                  if (showCharge)
                    Text(
                      s.charged > 0 ? 'Saldo dipotong ${rupiah(s.charged)}' : 'Saldo tidak dipotong',
                      style: style,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Satu layar penuh begitu petugas mencatat masuk atau keluar. HP bergetar supaya hasilnya terasa
/// walaupun layarnya sedang menghadap petugas.
class ParkingResult extends StatefulWidget {
  const ParkingResult({
    super.key,
    required this.event,
    required this.session,
    required this.plate,
    this.balance,
    required this.onShowQr,
  });

  final ParkingEvent event;
  final ParkingSession session;
  final String plate;

  /// Sisa saldo. Null untuk karcis.
  final int? balance;
  final VoidCallback onShowQr;

  @override
  State<ParkingResult> createState() => _ParkingResultState();
}

class _ParkingResultState extends State<ParkingResult> {
  @override
  void initState() {
    super.initState();
    unawaited(HapticFeedback.heavyImpact());
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    final now = Services.of(context).clock();
    final entered = widget.event == ParkingEvent.entered;
    final balance = widget.balance;
    final rows = [
      ('Lokasi', s.locationName),
      ('Masuk', _at(s.startedAt, now)),
      if (!entered && s.endedAt != null) ...[
        ('Keluar', _at(s.endedAt!, now)),
        ('Lama parkir', durationText(s.endedAt!.difference(s.startedAt))),
      ],
      if (balance != null) ...[
        if (entered) ('Saldo dipotong', rupiah(s.charged)),
        if (s.refunded > 0) ('Saldo dikembalikan', rupiah(s.refunded)),
        ('Sisa saldo', rupiah(balance)),
      ],
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        Semantics(
          liveRegion: true,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
            decoration: BoxDecoration(
              color: entered ? ParkOnColors.success : ParkOnColors.brand,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              spacing: 12,
              children: [
                const Icon(Icons.check_circle, size: 88, color: Colors.white),
                Text(
                  entered ? 'Berhasil masuk' : 'Berhasil keluar',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: Colors.white),
                ),
                PlateView(widget.plate),
              ],
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              spacing: 10,
              children: [
                for (final (label, value) in rows)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 12,
                    children: [
                      Expanded(
                        child: Text(
                          label,
                          style: TextStyle(fontSize: 16, color: Theme.of(context).colorScheme.onSurfaceVariant),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          value,
                          textAlign: TextAlign.end,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        if (entered)
          const StatusBanner(
            tone: Tone.warning,
            title: 'Saat keluar, tunjukkan QR ini lagi ke petugas',
            text: 'Parkir baru selesai setelah petugas mencatat Anda keluar.',
          )
        else
          const Text('Parkir selesai. Hati-hati di jalan.', textAlign: TextAlign.center),
        FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Selesai')),
        TextButton(onPressed: widget.onShowQr, child: const Text('Tampilkan QR lagi')),
      ],
    );
  }
}
