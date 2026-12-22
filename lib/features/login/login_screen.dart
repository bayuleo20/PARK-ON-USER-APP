import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../core/api_exception.dart';
import '../../core/auth_service.dart';
import '../../core/format.dart';
import '../tickets/tickets_screen.dart';

/// Masuk dengan nomor HP pemilik dan kode OTP. Karcis yang tersimpan di HP tetap bisa dibuka dari sini.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.notice, required this.onLoggedIn});

  /// Alasan sesi sebelumnya berakhir.
  final String? notice;
  final VoidCallback onLoggedIn;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const _resendAfter = 60;

  final _phone = TextEditingController();
  final _code = TextEditingController();
  OtpRequest? _sent;
  String? _error;
  bool _busy = false;
  int _wait = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function(AuthService auth) action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action(Services.of(context).auth);
    } on ApiFailure catch (e) {
      if (mounted) setState(() => _error = e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _request() async {
    final phone = _sent?.phone ?? toE164(_phone.text);
    if (phone == null) {
      setState(() => _error = 'Nomor HP tidak valid. Contoh: 0812 3456 7890.');
      return;
    }
    await _run((auth) async {
      final sent = await auth.requestOtp(phone);
      if (!mounted) return;
      _code.clear();
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        setState(() => _wait--);
        if (_wait <= 0) t.cancel();
      });
      setState(() {
        _sent = sent;
        _wait = _resendAfter;
      });
    });
  }

  Future<void> _verify() async {
    if (_code.text.length != 6) {
      setState(() => _error = 'Isi kode 6 angka.');
      return;
    }
    await _run((auth) async {
      await auth.verifyOtp(phone: _sent!.phone, code: _code.text);
      widget.onLoggedIn();
    });
  }

  void _changeNumber() {
    _timer?.cancel();
    setState(() {
      _sent = null;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final sent = _sent;
    final tickets = Services.of(context).tickets;
    return PopScope(
      canPop: sent == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _changeNumber();
      },
      child: Scaffold(
        appBar: AppBar(title: const ParkOnLogo(onDark: true)),
        body: PageBody(
          children: [
            if (widget.notice != null && sent == null) StatusBanner(tone: Tone.info, title: widget.notice!),
            if (sent == null) ..._phoneStep(context) else ..._codeStep(context, sent),
            if (sent == null)
              ListenableBuilder(
                listenable: tickets,
                builder: (context, _) => tickets.upcoming.isEmpty && tickets.orders.isEmpty
                    ? const SizedBox.shrink()
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 12,
                        children: [
                          const Divider(height: 32),
                          Text('Karcis di HP ini', style: Theme.of(context).textTheme.titleMedium),
                          if (tickets.orders.isNotEmpty) PendingTickets(tickets.orders),
                          for (final t in tickets.upcoming) TicketTile(t),
                        ],
                      ),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _phoneStep(BuildContext context) => [
        Text('Masuk', style: Theme.of(context).textTheme.headlineMedium),
        const Text(
          'Pakai nomor HP pemilik yang dicatat petugas saat kendaraan didaftarkan. '
          'Kami kirim kode 6 angka ke nomor itu.',
        ),
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          autofillHints: const [AutofillHints.telephoneNumber],
          style: const TextStyle(fontSize: 20),
          decoration: const InputDecoration(labelText: 'Nomor HP', hintText: '0812 3456 7890'),
          onSubmitted: (_) => _request(),
        ),
        if (_error != null) StatusBanner(tone: Tone.error, title: _error!),
        BusyButton(label: 'Kirim kode', busy: _busy, onPressed: _request),
      ];

  List<Widget> _codeStep(BuildContext context, OtpRequest sent) => [
        Text('Ketik kode', style: Theme.of(context).textTheme.headlineMedium),
        Text('Kode dikirim ke ${formatPhone(sent.phone)}. Berlaku 10 menit.'),
        if (sent.devCode != null)
          StatusBanner(
            tone: Tone.info,
            title: 'Uji coba: kode belum dikirim sungguhan.',
            text: 'Kodenya ${sent.devCode}.',
          ),
        TextField(
          controller: _code,
          autofocus: true,
          keyboardType: TextInputType.number,
          autofillHints: const [AutofillHints.oneTimeCode],
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: 8),
          decoration: const InputDecoration(labelText: 'Kode 6 angka'),
          onChanged: (v) {
            if (v.length == 6) unawaited(_verify());
          },
        ),
        if (_error != null) StatusBanner(tone: Tone.error, title: _error!),
        BusyButton(label: 'Masuk', busy: _busy, onPressed: _verify),
        TextButton(
          onPressed: _wait > 0 || _busy ? null : _request,
          child: Text(_wait > 0 ? 'Kirim ulang kode ($_wait detik)' : 'Kirim ulang kode'),
        ),
        TextButton(onPressed: _busy ? null : _changeNumber, child: const Text('Ganti nomor')),
      ];
}
