import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api_exception.dart';
import '../device/qr_tools.dart';
import 'services.dart';
import 'theme.dart';
import 'widgets.dart';

/// Bilah bawah dengan tombol Unduh dan Bagikan untuk bagian layar yang dibungkus [RepaintBoundary] berkunci [source].
/// Selalu terlihat tanpa menggulir. Gambarnya dibuat sekali, jadi ketukan berikutnya langsung jalan.
class ImageActionBar extends StatefulWidget {
  const ImageActionBar({super.key, required this.source, required this.name});

  final GlobalKey source;

  /// Nama berkas tanpa akhiran.
  final String name;

  @override
  State<ImageActionBar> createState() => _ImageActionBarState();
}

enum _Action { save, share }

class _ImageActionBarState extends State<ImageActionBar> {
  Uint8List? _png;
  _Action? _running;
  bool _saved = false;
  Timer? _savedTimer;

  @override
  void dispose() {
    _savedTimer?.cancel();
    super.dispose();
  }

  Future<void> _run(_Action action) async {
    if (_running != null) return;
    final tools = Services.of(context).qrTools;
    setState(() => _running = action);
    try {
      final png = _png ??= await captureImage(
        widget.source.currentContext!.findRenderObject()! as RenderRepaintBoundary,
        background: ParkOnColors.brandLight,
      );
      switch (action) {
        case _Action.share:
          // Menu bagikan HP punya tampilannya sendiri; tombol tidak perlu terus berputar di belakangnya.
          if (mounted) setState(() => _running = null);
          await tools.shareImage(png: png, name: widget.name);
        case _Action.save:
          await tools.saveImage(png: png, name: widget.name);
          if (mounted) _showSaved();
      }
    } on ApiFailure catch (e) {
      if (mounted) showMessage(context, e.userMessage);
    } on Exception {
      if (mounted) showMessage(context, 'Gambar tidak bisa dibuat. Coba lagi.');
    } finally {
      if (mounted) setState(() => _running = null);
    }
  }

  /// Cukup di tombolnya: pesan melayang akan menutupi QR.
  void _showSaved() {
    unawaited(HapticFeedback.lightImpact());
    _saved = true;
    _savedTimer?.cancel();
    _savedTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _saved = false);
    });
  }

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          border: Border(top: BorderSide(color: context.tones.outline)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: _saved
                          ? _button(_Action.save, 'Tersimpan', Icons.check_circle)
                          : _button(_Action.save, 'Unduh', Icons.download),
                    ),
                    Expanded(child: _button(_Action.share, 'Bagikan', Icons.ios_share)),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  /// Ukuran tombol tetap dan isinya berganti halus, supaya bilah tidak bergeser saat bekerja.
  Widget _button(_Action action, String label, IconData icon) {
    final content = AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: Row(
        key: ValueKey((label, _running == action)),
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 8,
        children: [
          if (_running == action)
            const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2.5))
          else
            Icon(icon, size: 24),
          Flexible(child: Text(label, textAlign: TextAlign.center)),
        ],
      ),
    );
    void onPressed() => unawaited(_run(action));
    return action == _Action.save
        ? OutlinedButton(onPressed: onPressed, child: content)
        : FilledButton(onPressed: onPressed, child: content);
  }
}
