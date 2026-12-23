import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../app/widgets.dart';
import '../../core/api_exception.dart';
import '../../core/auth_service.dart';
import '../../core/format.dart';

/// Masuk atau daftar dengan email dan kode OTP. Akun baru lalu diminta mengisi nomor HP.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.onLoggedIn});

  final VoidCallback onLoggedIn;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const _resendAfter = 60;

  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _code = TextEditingController();
  OtpRequest? _sent;

  /// Sudah masuk, tinggal nomor HP.
  bool _askPhone = false;
  String? _error;
  bool _busy = false;
  int _wait = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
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
    final email = _sent?.email ?? cleanEmail(_email.text);
    if (email == null) {
      setState(() => _error = 'Alamat email tidak valid. Contoh: nama@gmail.com.');
      return;
    }
    await _run((auth) async {
      final sent = await auth.requestOtp(email);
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
      final account = Services.of(context).account;
      await auth.verifyOtp(email: _sent!.email, code: _code.text);
      _timer?.cancel();
      await account.refresh();
      if (!mounted) return;
      if (account.account case final me? when me.phone == null) {
        setState(() => _askPhone = true);
      } else {
        widget.onLoggedIn();
      }
    });
  }

  Future<void> _savePhone() async {
    final phone = toE164(_phone.text);
    if (phone == null) {
      setState(() => _error = 'Nomor HP tidak valid. Contoh: 0812 3456 7890.');
      return;
    }
    await _run((_) async {
      await Services.of(context).account.setPhone(phone);
      widget.onLoggedIn();
    });
  }

  void _changeEmail() {
    _timer?.cancel();
    setState(() {
      _sent = null;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final sent = _sent;
    return PopScope(
      canPop: sent == null && !_askPhone,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _askPhone ? widget.onLoggedIn() : _changeEmail();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Masuk atau daftar')),
        body: PageBody(
          children: _askPhone
              ? _phoneStep(context)
              : sent == null
                  ? _emailStep(context)
                  : _codeStep(context, sent),
        ),
      ),
    );
  }

  List<Widget> _emailStep(BuildContext context) => [
        Text('Ketik email Anda', style: Theme.of(context).textTheme.headlineSmall),
        const Text('Kami kirim kode 6 angka ke email itu. Belum punya akun? Akun dibuat otomatis.'),
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          autofillHints: const [AutofillHints.email],
          style: const TextStyle(fontSize: 20),
          decoration: const InputDecoration(labelText: 'Email', hintText: 'nama@gmail.com'),
          onSubmitted: (_) => _request(),
        ),
        if (_error != null) StatusBanner(tone: Tone.error, title: _error!),
        BusyButton(label: 'Kirim kode', busy: _busy, onPressed: _request),
      ];

  List<Widget> _phoneStep(BuildContext context) => [
        Text('Nomor HP Anda', style: Theme.of(context).textTheme.headlineSmall),
        const Text('Dicatat di akun supaya CS bisa menghubungi Anda. Masuk tetap memakai email.'),
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          autofillHints: const [AutofillHints.telephoneNumber],
          style: const TextStyle(fontSize: 20),
          decoration: const InputDecoration(labelText: 'Nomor HP', hintText: '0812 3456 7890'),
          onSubmitted: (_) => _savePhone(),
        ),
        if (_error != null) StatusBanner(tone: Tone.error, title: _error!),
        BusyButton(label: 'Simpan', busy: _busy, onPressed: _savePhone),
        TextButton(onPressed: _busy ? null : widget.onLoggedIn, child: const Text('Nanti saja')),
      ];

  List<Widget> _codeStep(BuildContext context, OtpRequest sent) => [
        Text('Ketik kode', style: Theme.of(context).textTheme.headlineMedium),
        Text('Kode dikirim ke ${sent.email}. Berlaku 10 menit. Tidak ada? Cek folder spam.'),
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
        TextButton(onPressed: _busy ? null : _changeEmail, child: const Text('Ganti email')),
      ];
}
