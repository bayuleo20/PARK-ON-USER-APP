import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart' hide QrImage;
import 'package:qr_flutter/qr_flutter.dart' as qr_lib show QrImage;
import 'package:screen_brightness/screen_brightness.dart';

import '../core/api_exception.dart';
import 'plate_input.dart';
import 'theme.dart';

enum Tone { success, info, warning, error }

/// Kotak pesan dengan ikon dan warna sesuai [tone]. Hasil dibaca dari warna dan ikon dulu, baru teks.
class StatusBanner extends StatelessWidget {
  const StatusBanner({super.key, required this.tone, required this.title, this.text, this.action});

  final Tone tone;
  final String title;
  final String? text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (bg, fg, icon) = switch (tone) {
      Tone.success => (context.tones.successSoft, context.tones.onSuccessSoft, Icons.check_circle),
      Tone.warning => (scheme.tertiaryContainer, scheme.onTertiaryContainer, Icons.warning_amber_rounded),
      Tone.error => (scheme.errorContainer, scheme.onErrorContainer, Icons.error),
      Tone.info => (scheme.primaryContainer, scheme.onPrimaryContainer, Icons.info),
    };
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: fg),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(color: fg, fontSize: 16, fontWeight: FontWeight.w700, height: 1.35)),
                  if (text != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(text!, style: TextStyle(color: fg, fontSize: 16, height: 1.35)),
                    ),
                  ?action,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kegagalan memuat data, dengan tombol coba lagi.
class LoadError extends StatelessWidget {
  const LoadError({super.key, required this.error, required this.onRetry});

  final ApiFailure error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => StatusBanner(
        tone: Tone.error,
        title: error.userMessage,
        action: TextButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('Coba lagi')),
      );
}

/// Peringatan wajib checkout. Aturan: karcis yang belum checkout tidak bisa dipakai di lokasi lain;
/// pemilik kartu/QR yang tidak checkout ditagih lagi di lokasi berikutnya.
class CheckoutNotice extends StatelessWidget {
  const CheckoutNotice.ticket({super.key})
      : _text = 'Sebelum meninggalkan lokasi, tunjukkan QR karcis lagi ke petugas. Tanpa checkout, karcis '
            'tidak bisa dipakai lagi di lokasi Park-On lain hari itu.';
  const CheckoutNotice.balance({super.key})
      : _text = 'Sebelum meninggalkan lokasi, tunjukkan QR atau tap kartu lagi di petugas. Tanpa checkout, '
            'Anda ditagih lagi di lokasi parkir berikutnya.';

  final String _text;

  @override
  Widget build(BuildContext context) =>
      StatusBanner(tone: Tone.warning, title: 'Wajib checkout saat keluar', text: _text);
}

/// Catatan kecil (14 px).
class Note extends StatelessWidget {
  const Note(this.text, {super.key, this.center = false});

  /// Dihapus saat Park-On mulai menerima uang sungguhan.
  const Note.trialPayment({super.key})
      : text = 'Uji coba: pembayaran belum memakai uang sungguhan.',
        center = true;

  final String text;
  final bool center;

  @override
  Widget build(BuildContext context) => Text(
        text,
        textAlign: center ? TextAlign.center : null,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      );
}

/// Tombol yang menampilkan putaran dan tidak bisa ditekan lagi selama [busy].
class BusyButton extends StatelessWidget {
  const BusyButton({super.key, required this.label, required this.onPressed, this.busy = false, this.icon, this.primary = true});

  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final IconData? icon;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final child = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (busy)
          const Padding(
            padding: EdgeInsets.only(right: 10),
            child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.5)),
          )
        else if (icon != null)
          Padding(padding: const EdgeInsets.only(right: 10), child: Icon(icon)),
        Flexible(child: Text(label, textAlign: TextAlign.center)),
      ],
    );
    final action = busy ? null : onPressed;
    return primary ? FilledButton(onPressed: action, child: child) : OutlinedButton(onPressed: action, child: child);
  }
}

/// Pilihan besar: ikon, judul, dan penjelasan singkat.
class ChoiceCard extends StatelessWidget {
  const ChoiceCard({
    super.key,
    required this.icon,
    required this.title,
    required this.text,
    required this.onTap,
    this.primary = false,
  });

  final IconData icon;
  final String title;
  final String text;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = primary ? Colors.white : scheme.onSurface;
    final accent = primary ? Colors.white : scheme.primary;
    return Semantics(
      button: true,
      child: Card(
        color: primary ? ParkOnColors.brand : null,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              spacing: 16,
              children: [
                Icon(icon, size: 40, color: accent),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(title, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: fg)),
                      Text(text, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: fg)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: accent),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

const _plateStyle = TextStyle(
  fontFamily: 'PlusJakartaSans',
  fontWeight: FontWeight.w700,
  fontSize: 30,
  letterSpacing: 2,
  color: Colors.black,
);

/// Plat ditampilkan seperti plat asli, supaya mudah dicocokkan dengan kendaraan.
class PlateView extends StatelessWidget {
  const PlateView(this.plate, {super.key});

  final String plate;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(width: 3),
          borderRadius: BorderRadius.circular(8),
        ),
        child: FittedBox(fit: BoxFit.scaleDown, child: Text(plate, style: _plateStyle)),
      );
}

class PlateField extends StatelessWidget {
  const PlateField({
    super.key,
    required this.controller,
    required this.onSubmitted,
    this.onChanged,
    this.enabled = true,
  });

  final PlateController controller;
  final VoidCallback onSubmitted;
  final ValueChanged<String>? onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    const border = OutlineInputBorder(
      borderSide: BorderSide(width: 3),
      borderRadius: BorderRadius.all(Radius.circular(8)),
    );
    return TextField(
      controller: controller,
      enabled: enabled,
      autofocus: true,
      autocorrect: false,
      // Bukan enableSuggestions: false. Di Android itu menjadi tipe "visible password", dan
      // keyboard bisa mengabaikan textCapitalization.
      enableIMEPersonalizedLearning: false,
      textAlign: TextAlign.center,
      textCapitalization: TextCapitalization.characters,
      textInputAction: TextInputAction.done,
      style: _plateStyle,
      cursorColor: Colors.black,
      inputFormatters: plateInputFormatters,
      decoration: InputDecoration(
        hintText: 'N 1234 AB',
        hintStyle: _plateStyle.copyWith(color: Colors.black26),
        fillColor: Colors.white,
        enabledBorder: border,
        disabledBorder: border,
        focusedBorder: border,
      ),
      onChanged: onChanged,
      onSubmitted: (_) => onSubmitted(),
    );
  }
}

/// Gambar QR hitam di latar putih. Selama tampil, layar dibuat terang supaya mudah dipindai.
class QrImage extends StatefulWidget {
  const QrImage(this.data, {super.key, required this.label});

  final String data;
  final String label;

  @override
  State<QrImage> createState() => _QrImageState();
}

class _QrImageState extends State<QrImage> {
  _QrModules? _modules;

  @override
  void initState() {
    super.initState();
    _modules = _QrModules.encode(widget.data);
    unawaited(_brightness((b) => b.setApplicationScreenBrightness(1)));
  }

  @override
  void didUpdateWidget(QrImage old) {
    super.didUpdateWidget(old);
    if (old.data == widget.data) return;
    _modules?.vertices.dispose();
    _modules = _QrModules.encode(widget.data);
  }

  @override
  void dispose() {
    _modules?.vertices.dispose();
    unawaited(_brightness((b) => b.resetApplicationScreenBrightness()));
    super.dispose();
  }

  /// Hanya bantuan: HP yang menolak tetap menampilkan QR.
  static Future<void> _brightness(Future<void> Function(ScreenBrightness b) run) async {
    try {
      await run(ScreenBrightness.instance);
    } on Exception catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final modules = _modules;
    if (modules == null) return const Note('QR tidak bisa ditampilkan.', center: true);
    return Semantics(
      label: widget.label,
      child: AspectRatio(
        aspectRatio: 1,
        child: ColoredBox(color: Colors.white, child: CustomPaint(painter: _QrModulesPainter(modules))),
      ),
    );
  }
}

/// Kotak hitam QR sebagai satu bentuk. Menghitung isi QR dan menggambar ribuan kotak satu per satu berat di HP,
/// jadi dilakukan sekali per isi QR, bukan setiap layar digambar ulang.
class _QrModules {
  _QrModules._(this.count, this.vertices);

  static _QrModules? encode(String data) {
    final code = QrValidator.validate(data: data, errorCorrectionLevel: QrErrorCorrectLevel.M).qrCode;
    if (code == null) return null;
    final qr = qr_lib.QrImage(code);
    final n = qr.moduleCount;
    final points = <double>[];
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        if (!qr.isDark(y, x)) continue;
        final left = x.toDouble(), top = y.toDouble();
        while (x + 1 < n && qr.isDark(y, x + 1)) {
          x++;
        }
        final right = x + 1.0, bottom = top + 1;
        points.addAll([left, top, right, top, left, bottom, right, top, right, bottom, left, bottom]);
      }
    }
    return _QrModules._(n, ui.Vertices.raw(ui.VertexMode.triangles, Float32List.fromList(points)));
  }

  final int count;
  final ui.Vertices vertices;
}

class _QrModulesPainter extends CustomPainter {
  const _QrModulesPainter(this.modules);

  final _QrModules modules;

  @override
  void paint(Canvas canvas, Size size) => canvas
    ..save()
    ..scale(size.width / modules.count)
    ..drawVertices(modules.vertices, BlendMode.srcOver, Paint()..color = Colors.black)
    ..restore();

  @override
  bool shouldRepaint(_QrModulesPainter old) => old.modules != modules;
}

/// QR kendaraan dengan kepala biru. QRIS memakai `QrisCard` dan karcis memakai `TicketCard`, supaya ketiganya
/// tidak tertukar.
class VehicleQrPanel extends StatelessWidget {
  const VehicleQrPanel(this.data, {super.key, required this.label});

  final String data;
  final String label;

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 320),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
          foregroundDecoration: BoxDecoration(
            border: Border.all(color: ParkOnColors.brand, width: 3),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                color: ParkOnColors.brand,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 10,
                  children: [
                    Icon(Icons.qr_code_2, color: Colors.white),
                    Flexible(
                      child: Text(
                        'QR KENDARAAN',
                        style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(padding: const EdgeInsets.fromLTRB(20, 20, 20, 12), child: QrImage(data, label: label)),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Text(
                  'Tunjukkan ke petugas parkir. Ini bukan QRIS untuk membayar.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: ParkOnColors.ink, fontSize: 16, height: 1.35),
                ),
              ),
            ],
          ),
        ),
      );
}

/// Isi halaman: bisa digulir, lebar dibatasi supaya tetap rapi di tablet.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children, this.onRefresh});

  final List<Widget> children;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final list = SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          // Menggulir cukup menggeser gambar yang sudah jadi, tanpa menggambar ulang isinya.
          child: RepaintBoundary(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: children),
          ),
        ),
      ),
    );
    return SafeArea(top: false, child: onRefresh == null ? list : RefreshIndicator(onRefresh: onRefresh!, child: list));
  }
}

void showMessage(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 6)));

/// Konfirmasi untuk aksi yang berisiko. True jika pengguna setuju.
Future<bool> confirm(BuildContext context, {required String title, required String text, required String ok}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(text, style: Theme.of(context).textTheme.bodyMedium),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(ok)),
        ],
      ),
    ) ??
    false;

/// Tap di luar kolom isian menutup keyboard. Bawaan Flutter di HP membiarkannya terbuka.
/// Pindah ke kolom isian lain tidak menutup keyboard.
class DismissKeyboardOnTapOutside extends StatelessWidget {
  const DismissKeyboardOnTapOutside({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Actions(
        actions: {
          EditableTextTapOutsideIntent: CallbackAction<EditableTextTapOutsideIntent>(
            onInvoke: (intent) {
              intent.focusNode.unfocus();
              return null;
            },
          ),
        },
        child: child,
      );
}
