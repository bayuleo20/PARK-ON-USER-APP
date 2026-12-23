import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../app/widgets.dart';
import '../../device/card_reader.dart';

/// Ajakan menempelkan kartu Park-On ke HP. Pembaca NFC aktif selama panel ini tampil di layar teratas.
class CardTapPanel extends StatefulWidget {
  const CardTapPanel({super.key, required this.onCard, required this.unsupportedText, this.busy = false});

  final ValueChanged<String> onCard;

  /// Jalan lain bila HP tidak punya NFC.
  final String unsupportedText;

  /// Kartu yang ditempelkan diabaikan selama permintaan sebelumnya berjalan.
  final bool busy;

  @override
  State<CardTapPanel> createState() => _CardTapPanelState();
}

class _CardTapPanelState extends State<CardTapPanel> {
  late final CardReader _reader = Services.of(context).cardReader;
  StreamSubscription<CardEvent>? _sub;
  NfcStatus? _status;
  String? _problem;

  @override
  void initState() {
    super.initState();
    _sub = _reader.events().listen(
          _onEvent,
          onError: (Object _) => setState(() => _status = NfcStatus.unsupported),
        );
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }

  void _onEvent(CardEvent e) {
    if (e is CardStatus) return setState(() => _status = e.status);
    if (widget.busy || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    setState(() => _problem = e is CardRejected ? e.message : null);
    if (e is CardFound) widget.onCard(e.uid);
  }

  Future<void> _do(Future<void> Function() action, String failed) async {
    try {
      await action();
    } on Exception {
      if (mounted) showMessage(context, failed);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_status == NfcStatus.unsupported) {
      return StatusBanner(tone: Tone.info, title: 'HP ini tidak bisa membaca kartu', text: widget.unsupportedText);
    }
    final off = _status == NfcStatus.off;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            if (widget.busy)
              const SizedBox(height: 72, child: Center(child: CircularProgressIndicator()))
            else
              Icon(Icons.contactless_outlined, size: 72, color: Theme.of(context).colorScheme.primary),
            Text(
              off ? 'NFC di HP ini mati' : 'Tempelkan kartu Park-On',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(
              switch (_status) {
                NfcStatus.off => 'Nyalakan NFC supaya HP bisa membaca kartu.',
                NfcStatus.idle => 'Tekan tombol di bawah, lalu tempelkan kartu ke bagian atas iPhone.',
                _ => 'Tempelkan kartu ke bagian belakang HP dan tahan sebentar.',
              },
              textAlign: TextAlign.center,
            ),
            if (_problem != null) StatusBanner(tone: Tone.error, title: _problem!),
            if (off)
              BusyButton(
                label: 'Nyalakan NFC',
                onPressed: () => _do(_reader.openSettings, 'Buka pengaturan HP, lalu nyalakan NFC.'),
              ),
            if (_status == NfcStatus.idle)
              BusyButton(
                label: 'Tempel kartu',
                icon: Icons.contactless_outlined,
                onPressed: widget.busy ? null : () => _do(_reader.start, 'Pembaca kartu tidak bisa dibuka. Coba lagi.'),
              ),
          ],
        ),
      ),
    );
  }
}
