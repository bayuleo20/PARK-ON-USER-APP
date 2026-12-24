import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/qris_card.dart';
import '../../app/qris_view.dart';
import '../../app/widgets.dart';
import '../../core/api_exception.dart';
import '../../core/format.dart';
import '../../data/account_controller.dart';
import '../../data/card_controller.dart';
import '../../data/models.dart';
import '../../data/payment_orders.dart';

/// Isi saldo satu plat: pilih nominal, bayar, lalu hasilnya tampil di layar yang sama.
class TopupScreen extends StatefulWidget {
  /// Saldo di akun yang masuk.
  TopupScreen.vehicle(AccountController account, Wallet wallet, {super.key, this.order})
      : plate = wallet.plate,
        pay = ((amount) => account.topup(wallet.id, amount)),
        finish = account.finishTopup,
        discard = account.discardTopup;

  /// Tanpa masuk, dengan kartu atau QR.
  TopupScreen.card(CardController cards, {super.key, required CardProof card, required this.plate, this.order})
      : pay = ((amount) => cards.topup(card, amount)),
        finish = cards.finish,
        discard = cards.discard;

  final String plate;
  final Future<TopupOutcome> Function(int amount) pay;
  final Future<TopupResult> Function(PaymentOrder order) finish;
  final Future<void> Function(PaymentOrder order) discard;

  /// Lanjutkan pembayaran yang belum selesai.
  final PaymentOrder? order;

  @override
  State<TopupScreen> createState() => _TopupScreenState();
}

class _TopupScreenState extends State<TopupScreen> {
  final _other = TextEditingController();
  int? _amount = 50000;
  bool _busy = false;
  ApiFailure? _error;
  TopupResult? _done;
  late PaymentOrder? _order = widget.order;

  @override
  void dispose() {
    _other.dispose();
    super.dispose();
  }

  bool get _valid => _amount != null && _amount! >= topupMin && _amount! <= topupMax;

  void _pick(int amount) => setState(() {
        _amount = amount;
        _other.clear();
        _error = null;
      });

  Future<void> _pay() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await widget.pay(_amount!);
      if (!mounted) return;
      setState(() {
        _done = r.result;
        _order = r.order;
      });
    } on ApiFailure catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _finish(PaymentOrder o) async {
    final r = await widget.finish(o);
    if (mounted) setState(() => _done = r);
  }

  Future<void> _close(PaymentOrder o) async {
    await widget.discard(o);
    if (mounted) setState(() => _order = null);
  }

  @override
  Widget build(BuildContext context) {
    final done = _done;
    final order = _order;
    return Scaffold(
      appBar: AppBar(title: const Text('Isi saldo')),
      body: PageBody(
        children: done != null
            ? _success(context, done)
            : order != null
                ? [
                    Center(child: PlateView(widget.plate)),
                    QrisView(
                      payment: order.payment,
                      afterPaid: 'Setelah lunas, saldo bertambah dan layar ini berubah sendiri.',
                      onPaid: () => _finish(order),
                      onClosed: () => _close(order),
                    ),
                  ]
                : _form(context),
      ),
    );
  }

  List<Widget> _success(BuildContext context, TopupResult r) => [
        const Icon(Icons.check_circle, size: 72, color: Color(0xFF1B7A43)),
        Text(
          'Saldo bertambah ${rupiah(r.amount)}',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        Center(child: PlateView(widget.plate)),
        Text('Saldo sekarang ${rupiah(r.balance)}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 20)),
        FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Selesai')),
      ];

  List<Widget> _form(BuildContext context) => [
        Center(child: PlateView(widget.plate)),
        Text('Pilih nominal', style: Theme.of(context).textTheme.titleMedium),
        for (var i = 0; i < topupPresets.length; i += 2)
          Row(
            spacing: 12,
            children: [
              for (final n in topupPresets.sublist(i, i + 2))
                Expanded(
                  child: Semantics(
                    selected: _amount == n,
                    child: _amount == n
                        ? FilledButton(onPressed: _busy ? null : () => _pick(n), child: Text(rupiah(n)))
                        : OutlinedButton(
                            style: OutlinedButton.styleFrom(minimumSize: const Size(88, 56)),
                            onPressed: _busy ? null : () => _pick(n),
                            child: Text(rupiah(n)),
                          ),
                  ),
                ),
            ],
          ),
        TextField(
          controller: _other,
          enabled: !_busy,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(7),
            TextInputFormatter.withFunction((_, v) {
              if (v.text.isEmpty) return v;
              final text = rupiah(int.parse(v.text)).substring(2);
              return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
            }),
          ],
          style: const TextStyle(fontSize: 20),
          decoration: InputDecoration(
            labelText: 'Atau ketik nominal lain',
            prefixText: 'Rp',
            errorText: _amount != null && !_valid ? 'Antara ${rupiah(topupMin)} dan ${rupiah(topupMax)}' : null,
          ),
          onChanged: (v) => setState(() {
            _amount = int.tryParse(v.replaceAll('.', ''));
            _error = null;
          }),
        ),
        if (_error != null)
          StatusBanner(
            tone: Tone.error,
            title: _error!.userMessage,
            text: _error is NetworkException
                ? 'Tekan Bayar lagi dengan nominal yang sama. Pembayaran yang sudah masuk tidak akan ditagih dua kali.'
                : null,
          ),
        BusyButton(
          label: _valid ? 'Bayar ${rupiah(_amount!)}' : 'Bayar',
          trailing: const QrisMark(),
          busy: _busy,
          onPressed: _valid ? _pay : null,
        ),
        const Note.trialPayment(),
      ];
}
