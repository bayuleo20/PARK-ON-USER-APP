import 'package:material_ui/material_ui.dart';

import 'theme.dart';
import 'widgets.dart';

/// Merah segitiga QRIS (Pantone Red 032C) menurut acuan tampilan QRIS ASPI, bukan warna brand Park-On.
const _qrisRed = Color(0xFFEF3340);

/// Identitas penerima di dalam isi QRIS (format EMV). Null jika tidak tertulis; jangan diisi karangan.
({String? merchant, String? nmid}) readQris(String payload) {
  final tags = _tags(payload);
  final national = _tags(tags['51'] ?? '');
  final nmid = national['00'] == 'ID.CO.QRIS.WWW' ? national['02'] : null;
  return (merchant: tags['59'], nmid: nmid);
}

/// Pasangan tag (2 angka), panjang (2 angka), isi. Kosong jika susunannya rusak.
Map<String, String> _tags(String s) {
  final out = <String, String>{};
  var i = 0;
  while (i < s.length) {
    if (i + 4 > s.length) return const {};
    final length = int.tryParse(s.substring(i + 2, i + 4));
    if (length == null || length < 0 || i + 4 + length > s.length) return const {};
    out[s.substring(i, i + 2)] = s.substring(i + 4, i + 4 + length);
    i += 4 + length;
  }
  return out;
}

/// QRIS dengan tampilan standar nasional (Buletin ASPI 3/III/2021): logo QRIS, nama merchant, NMID, QR, dan
/// slogan. Logo merchant atau aplikasi tidak boleh ada di area ini.
class QrisCard extends StatelessWidget {
  const QrisCard(this.data, {super.key, required this.label});

  final String data;
  final String label;

  @override
  Widget build(BuildContext context) {
    final id = readQris(data);
    const ink = TextStyle(color: Colors.black, height: 1.3);
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 340),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.tones.outline),
        ),
        child: CustomPaint(
          painter: const _TrianglePainter(),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  spacing: 10,
                  children: [
                    const QrisLogo(height: 34),
                    Expanded(
                      child: MediaQuery.withClampedTextScaling(
                        maxScaleFactor: 1.2,
                        child: Text(
                          'QR Code Standar\nPembayaran Nasional',
                          style: ink.copyWith(fontSize: 11, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                if (id.merchant != null)
                  Text(
                    id.merchant!.toUpperCase(),
                    textAlign: TextAlign.center,
                    style: ink.copyWith(fontSize: 20, fontWeight: FontWeight.w700),
                  ),
                if (id.nmid != null)
                  Text('NMID: ${id.nmid}', textAlign: TextAlign.center, style: ink.copyWith(fontSize: 14)),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: QrImage(data, label: label),
                ),
                const SizedBox(height: 16),
                Text(
                  'SATU QRIS UNTUK SEMUA',
                  textAlign: TextAlign.center,
                  style: ink.copyWith(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                Text(
                  'Cek aplikasi penyelenggara\ndi www.aspi-qris.id',
                  textAlign: TextAlign.center,
                  style: ink.copyWith(fontSize: 14),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Dua segitiga merah khas QRIS: di tepi kiri dan di sudut kanan bawah.
class _TrianglePainter extends CustomPainter {
  const _TrianglePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = _qrisRed;
    final Size(width: w, height: h) = size;
    canvas
      ..drawPath(Path()..addPolygon([Offset(0, h * .2), Offset(30, h * .2 + 44), Offset(0, h * .2 + 88)], true), paint)
      ..drawPath(Path()..addPolygon([Offset(w, h - 84), Offset(w, h), Offset(w - 84, h)], true), paint);
  }

  @override
  bool shouldRepaint(_TrianglePainter old) => false;
}

/// Logo QRIS di pil putih untuk tombol yang berujung membayar. Ikon QR biasa (`qr_code_2`) hanya untuk QR parkir.
class QrisMark extends StatelessWidget {
  const QrisMark({super.key});

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6)),
        child: const Padding(padding: EdgeInsets.fromLTRB(7, 5, 7, 4), child: QrisLogo(height: 16)),
      );
}

/// Logo QRIS hitam, digambar dari bentuknya supaya tajam dan tidak menambah aset.
class QrisLogo extends StatelessWidget {
  const QrisLogo({super.key, required this.height});

  final double height;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'QRIS',
        image: true,
        child: CustomPaint(size: Size(height * 80 / 29.5, height), painter: const _QrisLogoPainter()),
      );
}

class _QrisLogoPainter extends CustomPainter {
  const _QrisLogoPainter();

  static final _path = () {
    final p = Path()..fillType = PathFillType.nonZero;
    void rect(double l, double t, double r, double b) => p.addRect(Rect.fromLTRB(l, t, r, b));
    void poly(List<(double, double)> points) => p.addPolygon([for (final (x, y) in points) Offset(x, y)], true);
    // Siku di kiri atas dan kanan bawah.
    poly([(0, 0), (10.2, 0), (10.2, 1.3), (1.3, 1.3), (1.3, 10.2), (0, 10.2)]);
    poly([(80, 16.5), (80, 27.4), (69.8, 27.4), (69.8, 26.1), (78.7, 26.1), (78.7, 16.5)]);
    // Q
    poly([(3.1, 2.9), (8.2, 2.9), (8.2, 18.1), (15.8, 18.1), (15.8, 23.2), (3.1, 23.2)]);
    poly([(10.7, 2.9), (23.4, 2.9), (23.4, 15.6), (18.3, 15.6), (18.3, 7.9), (10.7, 7.9)]);
    rect(18.3, 18.1, 23.4, 29.5);
    rect(10.7, 10.5, 15.8, 11.8);
    rect(10.7, 14.3, 15.8, 15.6);
    rect(10.7, 11.8, 12, 14.3);
    rect(14.5, 11.8, 15.8, 14.3);
    // R
    poly([
      (25.9, 2.9), (46.3, 2.9), (46.3, 15.6), (38.3, 15.6), (46.3, 23.2), (38.6, 23.2), //
      (31, 15.6), (31, 23.2), (25.9, 23.2), (25.9, 10.5), (41.2, 10.5), (41.2, 7.9), (25.9, 7.9),
    ]);
    // I
    rect(48.8, 2.9, 53.9, 23.2);
    // S
    poly([
      (56.4, 2.9), (76.7, 2.9), (76.7, 7.9), (64, 7.9), (64, 10.5), (76.7, 10.5), //
      (76.7, 23.2), (56.4, 23.2), (56.4, 18.1), (69.1, 18.1), (69.1, 15.6), (56.4, 15.6),
    ]);
    return p;
  }();

  @override
  void paint(Canvas canvas, Size size) => canvas
    ..scale(size.height / 29.5)
    ..drawPath(_path, Paint()..color = Colors.black);

  @override
  bool shouldRepaint(_QrisLogoPainter old) => false;
}
