import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../data/models.dart';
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
