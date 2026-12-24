import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../core/api_exception.dart';

class QrToolsFailure extends ApiFailure {
  const QrToolsFailure(this.userMessage);

  @override
  final String userMessage;
}

/// Kamera, galeri, dan menu bagikan HP. Dipisah supaya layar bisa diuji tanpa perangkat.
abstract interface class QrTools {
  /// Isi QR dari kamera, atau null jika dibatalkan.
  Future<String?> scan(BuildContext context);

  /// Isi QR dari gambar di galeri, atau null jika dibatalkan.
  Future<String?> fromGallery();

  /// Bagikan [qr] sebagai gambar yang bisa disimpan atau dicetak.
  Future<void> shareQr({required String qr, required String plate});

  /// Bagikan gambar PNG yang sudah jadi, mis. karcis. [name] tanpa akhiran.
  Future<void> shareImage({required Uint8List png, required String name});

  /// Simpan gambar PNG langsung ke Galeri HP.
  Future<void> saveImage({required Uint8List png, required String name});

  Future<void> shareText(String text);
}

class PlatformQrTools implements QrTools {
  @override
  Future<String?> scan(BuildContext context) =>
      Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const _ScanScreen()));

  @override
  Future<String?> fromGallery() async {
    final BarcodeCapture? found;
    final scanner = MobileScannerController(autoStart: false);
    try {
      final image = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (image == null) return null;
      found = await scanner.analyzeImage(image.path, formats: const [BarcodeFormat.qrCode]);
    } on Exception {
      throw const QrToolsFailure('Gambar tidak bisa dibuka. Pilih gambar lain.');
    } finally {
      await scanner.dispose();
    }
    return _firstText(found) ??
        (throw const QrToolsFailure('Tidak ada QR yang terbaca di gambar ini. Pilih gambar yang lebih jelas.'));
  }

  @override
  Future<void> shareQr({required String qr, required String plate}) async {
    final Uint8List png;
    try {
      png = await renderQrCard(qr: qr, plate: plate);
    } on Exception {
      throw const QrToolsFailure('QR tidak bisa dibagikan dari HP ini.');
    }
    await shareImage(png: png, name: 'QR Park-On $plate');
  }

  @override
  Future<void> shareImage({required Uint8List png, required String name}) async {
    try {
      await SharePlus.instance.share(ShareParams(
        files: [XFile.fromData(png, mimeType: 'image/png', name: '$name.png')],
        fileNameOverrides: ['$name.png'],
        sharePositionOrigin: const Rect.fromLTWH(0, 0, 1, 1),
      ));
    } on Exception {
      throw const QrToolsFailure('Gambar tidak bisa dibagikan dari HP ini.');
    }
  }

  @override
  Future<void> saveImage({required Uint8List png, required String name}) async {
    try {
      await Gal.putImageBytes(png, name: name);
    } on GalException catch (e) {
      throw QrToolsFailure(switch (e.type) {
        GalExceptionType.permissionDenied =>
          'Park-On belum diizinkan menyimpan ke Galeri. Izinkan di pengaturan HP, atau pakai Bagikan.',
        GalExceptionType.notEnoughSpace => 'Penyimpanan HP penuh. Hapus beberapa file, lalu coba lagi.',
        _ => 'Gambar tidak bisa disimpan di HP ini. Pakai Bagikan.',
      });
    }
  }

  @override
  Future<void> shareText(String text) async {
    try {
      await SharePlus.instance
          .share(ShareParams(text: text, sharePositionOrigin: const Rect.fromLTWH(0, 0, 1, 1)));
    } on Exception {
      throw const QrToolsFailure('Tidak bisa dibagikan dari HP ini. Salin kodenya saja.');
    }
  }
}

String? _firstText(BarcodeCapture? capture) {
  for (final b in capture?.barcodes ?? const <Barcode>[]) {
    if (b.rawValue case final String v when v.isNotEmpty) return v;
  }
  return null;
}

/// Gambar PNG siap cetak: QR, plat, dan catatan untuk pemegangnya.
Future<Uint8List> renderQrCard({required String qr, required String plate}) async {
  const width = 1000.0, height = 1280.0, margin = 100.0, side = width - 2 * margin;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..drawColor(Colors.white, BlendMode.src);

  void text(String s, double top, double size, FontWeight weight) {
    final p = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(color: Colors.black, fontSize: size, fontWeight: weight, fontFamily: 'PlusJakartaSans'),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(minWidth: side, maxWidth: side);
    p.paint(canvas, Offset(margin, top));
    p.dispose();
  }

  canvas
    ..save()
    ..translate(margin, margin);
  QrPainter(data: qr, version: QrVersions.auto, errorCorrectionLevel: QrErrorCorrectLevel.M)
      .paint(canvas, const Size(side, side));
  canvas.restore();
  text(plate, 940, 96, FontWeight.w700);
  text('QR kendaraan Park-On. Tunjukkan ke petugas saat masuk dan keluar.', 1090, 36, FontWeight.w600);

  final picture = recorder.endRecording();
  final image = await picture.toImage(width.toInt(), height.toInt());
  picture.dispose();
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

/// Gambar PNG dari bagian layar yang dibungkus [RepaintBoundary], dengan latar [background] di sekelilingnya.
Future<Uint8List> captureImage(RenderRepaintBoundary boundary, {required Color background}) async {
  const scale = 3.0, margin = 16 * scale;
  final card = await boundary.toImage(pixelRatio: scale);
  final recorder = ui.PictureRecorder();
  Canvas(recorder)
    ..drawColor(background, BlendMode.src)
    ..drawImage(card, const Offset(margin, margin), Paint());
  final picture = recorder.endRecording();
  final image = await picture.toImage(card.width + 2 * margin.toInt(), card.height + 2 * margin.toInt());
  picture.dispose();
  card.dispose();
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

/// Kamera pembaca QR. Menutup diri dengan isi QR pertama yang terbaca.
class _ScanScreen extends StatefulWidget {
  const _ScanScreen();

  @override
  State<_ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<_ScanScreen> {
  final _camera = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  bool _found = false;

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    final text = _firstText(capture);
    if (_found || text == null) return;
    _found = true;
    Navigator.pop(context, text);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Scan QR')),
        body: Column(
          children: [
            Expanded(
              child: MobileScanner(
                controller: _camera,
                onDetect: _onDetect,
                errorBuilder: (context, _) => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Kamera tidak bisa dibuka. Izinkan kamera untuk Park-On di pengaturan HP, '
                      'atau kembali lalu pilih gambar QR dari galeri.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            ),
            const SafeArea(
              top: false,
              child: Padding(padding: EdgeInsets.all(20), child: Text('Arahkan kamera ke QR kendaraan Park-On.')),
            ),
          ],
        ),
      );
}
