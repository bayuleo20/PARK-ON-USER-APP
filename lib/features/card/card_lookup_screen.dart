import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../core/api_exception.dart';
import '../../core/format.dart';
import '../../data/card_controller.dart';
import '../../data/models.dart';
import '../vehicles/topup_screen.dart';

/// Isi plat dan 4 karakter terakhir nomor kartu, lalu lihat saldo atau ([topup]) lanjut ke isi saldo.
/// Plat saja tidak cukup karena plat terlihat siapa saja.
class CardLookupScreen extends StatefulWidget {
  const CardLookupScreen({super.key, this.topup = false});

  final bool topup;

  @override
  State<CardLookupScreen> createState() => _CardLookupScreenState();
}

class _CardLookupScreenState extends State<CardLookupScreen> {
  final _plate = TextEditingController();
  final _suffix = TextEditingController();
  CardBalance? _result;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _plate.dispose();
    _suffix.dispose();
    super.dispose();
  }

  CardProof get _card => (plate: cleanPlate(_plate.text), suffix: _suffix.text);

  void _edited() => setState(() {
        _result = null;
        _error = null;
      });

  Future<void> _submit() async {
    if (_busy) return;
    final card = _card;
    if (card.plate.length < 3 || card.suffix.length != 4) {
      setState(() => _error = card.plate.length < 3 ? 'Isi plat nomor.' : 'Isi 4 karakter terakhir nomor kartu.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
    });
    try {
      final cards = Services.of(context).cards;
      final r = await cards.balance(card);
      if (!mounted) return;
      if (widget.topup) {
        unawaited(Navigator.pushReplacement(context, _topupRoute(cards, card, r)));
      } else {
        setState(() => _result = r);
      }
    } on ApiFailure catch (e) {
      if (mounted) setState(() => _error = e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Route<void> _topupRoute(CardController cards, CardProof card, CardBalance r) =>
      MaterialPageRoute<void>(builder: (_) => TopupScreen.card(cards, card: card, plate: r.plate));

  /// Setelah isi saldo, muat ulang supaya saldo lama tidak tertinggal di layar.
  Future<void> _topup(CardBalance r) async {
    await Navigator.push(context, _topupRoute(Services.of(context).cards, _card, r));
    if (mounted) await _submit();
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;
    return Scaffold(
      appBar: AppBar(title: Text(widget.topup ? 'Isi saldo' : 'Cek saldo')),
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
          if (r == null)
            BusyButton(label: widget.topup ? 'Lanjut' : 'Cek saldo', busy: _busy, onPressed: _submit)
          else
            _Balance(r, onTopup: () => unawaited(_topup(r))),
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
