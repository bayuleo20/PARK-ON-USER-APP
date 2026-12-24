import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/plate_input.dart';
import '../../app/services.dart';
import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../core/api_exception.dart';
import '../../core/format.dart';
import '../../data/card_controller.dart';
import '../../data/models.dart';
import '../../device/qr_tools.dart';
import '../vehicles/topup_screen.dart';
import 'card_tap_panel.dart';

/// Kenali kartu atau QR, lalu lihat saldo atau ([topup]) lanjut ke isi saldo. Tanpa masuk.
class CardLookupScreen extends StatefulWidget {
  const CardLookupScreen({super.key, this.topup = false});

  final bool topup;

  @override
  State<CardLookupScreen> createState() => _CardLookupScreenState();
}

class _CardLookupScreenState extends State<CardLookupScreen> {
  ApiFailure? _error;
  bool _busy = false;

  Future<void> _open(CardProof card) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await Services.of(context).cards.balance(card);
      if (mounted) unawaited(Navigator.push(context, cardResultRoute(context, card, r, topup: widget.topup)));
    } on ApiFailure catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _qr(Future<String?> Function() read) async {
    if (_busy) return;
    setState(() => _error = null);
    try {
      final text = await read();
      if (text == null || !mounted) return;
      if (!isVehicleQr(text)) {
        throw QrToolsFailure(
          isQris(text)
              ? 'Ini QRIS untuk membayar, bukan QR kendaraan. Bayar QRIS lewat aplikasi bank atau e-wallet.'
              : 'Ini bukan QR kendaraan Park-On. Karcis harian tidak punya saldo.',
        );
      }
      await _open(CardProof.qr(text));
    } on ApiFailure catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final qr = Services.of(context).qrTools;
    return Scaffold(
      appBar: AppBar(title: Text(widget.topup ? 'Isi saldo' : 'Cek saldo')),
      body: PageBody(
        children: [
          CardTapPanel(
            busy: _busy,
            onCard: (uid) => _open(CardProof.card(uid)),
            unsupportedText: 'Pakai QR kendaraan, atau ketik nomor kartu.',
          ),
          if (_error != null) StatusBanner(tone: Tone.error, title: _error!.userMessage),
          Text('Atau pakai QR kendaraan', style: Theme.of(context).textTheme.titleMedium),
          BusyButton(
            label: 'Scan QR',
            icon: Icons.qr_code_scanner,
            primary: false,
            onPressed: _busy ? null : () => _qr(() => qr.scan(context)),
          ),
          BusyButton(
            label: 'Pilih gambar QR dari galeri',
            icon: Icons.image_outlined,
            primary: false,
            onPressed: _busy ? null : () => _qr(qr.fromGallery),
          ),
          TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => CardNumberScreen(topup: widget.topup)),
            ),
            child: const Text('Kartu tidak terbaca? Ketik nomor kartu'),
          ),
        ],
      ),
    );
  }
}

Route<void> cardResultRoute(BuildContext context, CardProof card, CardBalance r, {required bool topup}) =>
    MaterialPageRoute<void>(
      builder: (_) => topup
          ? TopupScreen.card(Services.of(context).cards, card: card, plate: r.plate)
          : CardBalanceScreen(card: card, balance: r),
    );

/// Saldo dari kartu atau QR yang baru dibaca.
class CardBalanceScreen extends StatefulWidget {
  const CardBalanceScreen({super.key, required this.card, required this.balance});

  final CardProof card;
  final CardBalance balance;

  @override
  State<CardBalanceScreen> createState() => _CardBalanceScreenState();
}

class _CardBalanceScreenState extends State<CardBalanceScreen> {
  late CardBalance _balance = widget.balance;
  ApiFailure? _error;

  /// Setelah isi saldo, muat ulang supaya saldo lama tidak tertinggal di layar.
  Future<void> _topup() async {
    final cards = Services.of(context).cards;
    await Navigator.push(context, cardResultRoute(context, widget.card, _balance, topup: true));
    try {
      final r = await cards.balance(widget.card);
      if (mounted) {
        setState(() {
          _balance = r;
          _error = null;
        });
      }
    } on ApiFailure catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Saldo')),
        body: PageBody(
          children: [
            _Balance(_balance, onTopup: () => unawaited(_topup())),
            if (_error != null)
              StatusBanner(tone: Tone.warning, title: 'Saldo belum bisa diperbarui', text: _error!.userMessage),
            const CheckoutNotice.balance(),
          ],
        ),
      );
}

/// Cadangan bila kartu tidak bisa ditempel dan tidak ada QR: plat dan 4 karakter terakhir nomor kartu.
/// Plat saja tidak cukup karena plat terlihat siapa saja.
class CardNumberScreen extends StatefulWidget {
  const CardNumberScreen({super.key, this.topup = false});

  final bool topup;

  @override
  State<CardNumberScreen> createState() => _CardNumberScreenState();
}

class _CardNumberScreenState extends State<CardNumberScreen> {
  final _plate = PlateController();
  final _suffix = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _plate.dispose();
    _suffix.dispose();
    super.dispose();
  }

    void _edited() => setState(() => _error = null);

  Future<void> _submit() async {
    if (_busy) return;
    final plate = cleanPlate(_plate.text);
    if (plate.length < 3 || _suffix.text.length != 4) {
      setState(() => _error = plate.length < 3 ? 'Isi plat nomor.' : 'Isi 4 karakter terakhir nomor kartu.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final card = CardProof.plate(plate, _suffix.text);
      final r = await Services.of(context).cards.balance(card);
      if (mounted) unawaited(Navigator.push(context, cardResultRoute(context, card, r, topup: widget.topup)));
    } on ApiFailure catch (e) {
      if (mounted) setState(() => _error = e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ketik nomor kartu')),
      body: PageBody(
        children: [
          Text('Plat nomor', style: Theme.of(context).textTheme.titleMedium),
          PlateField(
            controller: _plate,
            enabled: !_busy,
            onChanged: (_) => _edited(),
            onSubmitted: () => FocusScope.of(context).nextFocus(),
          ),
          Text('4 karakter terakhir nomor kartu', style: Theme.of(context).textTheme.titleMedium),
          TextField(
            controller: _suffix,
            enabled: !_busy,
            autocorrect: false,
            enableSuggestions: false,
            textAlign: TextAlign.center,
            textCapitalization: TextCapitalization.characters,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: 4),
            decoration: const InputDecoration(hintText: '9F3A'),
            inputFormatters: [
              TextInputFormatter.withFunction((_, v) => v.copyWith(text: v.text.toUpperCase())),
              FilteringTextInputFormatter.allow(RegExp('[0-9A-F]')),
              LengthLimitingTextInputFormatter(4),
            ],
            onChanged: (_) => _edited(),
            onSubmitted: (_) => _submit(),
          ),
          const _CardHelp(),
          if (_error != null) StatusBanner(tone: Tone.error, title: _error!),
          BusyButton(label: 'Lanjut', busy: _busy, onPressed: _submit),
        ],
      ),
    );
  }
}

class _Balance extends StatelessWidget {
  const _Balance(this.balance, {required this.onTopup});

  final CardBalance balance;
  final VoidCallback onTopup;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              Text('${balance.plate} · ${balance.type?.label ?? 'Kendaraan'}'),
              const Text('Saldo parkir'),
              Text(rupiah(balance.balance), style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontSize: 36)),
              BusyButton(label: 'Isi saldo', icon: Icons.add, onPressed: onTopup),
            ],
          ),
        ),
      );
}

/// Contoh letak 4 karakter terakhir. Ilustrasi saja: belum dipastikan nomor kartu tercetak di kartu.
class _CardHelp extends StatelessWidget {
  const _CardHelp();

  static const _number = TextStyle(fontSize: 20, fontWeight: FontWeight.w600, letterSpacing: 1);

  @override
  Widget build(BuildContext context) => Card(
        child: ExpansionTile(
          title: const Text('Di mana nomor kartu saya?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          shape: const Border(),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              label: 'Contoh: 4 karakter terakhir nomor kartu adalah 9F3A',
              excludeSemantics: true,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: ParkOnColors.brand, borderRadius: BorderRadius.circular(12)),
                child: Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('04 A1 B2 C3 D4', style: _number.copyWith(color: ParkOnColors.brandLight)),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: ParkOnColors.accent, borderRadius: BorderRadius.circular(6)),
                      child: Text('9F3A', style: _number.copyWith(color: ParkOnColors.ink)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Isi 4 karakter paling belakang dari nomor kartu: angka 0 sampai 9 atau huruf A sampai F. '
              'Jika tidak tahu, tanyakan ke petugas parkir.',
            ),
          ],
        ),
      );
}
