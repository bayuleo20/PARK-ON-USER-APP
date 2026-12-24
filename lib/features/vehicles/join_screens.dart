import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/code_input.dart';
import '../../app/services.dart';
import '../../app/widgets.dart';
import '../../core/api_exception.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import 'members_screen.dart';
import 'vehicle_qr_screen.dart';

/// Masukkan kode undangan untuk ikut memakai saldo orang lain.
class JoinScreen extends StatefulWidget {
  const JoinScreen({super.key});

  @override
  State<JoinScreen> createState() => _JoinScreenState();
}

class _JoinScreenState extends State<JoinScreen> {
  final _code = InvitationCodeController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text ?? '';
    if (!mounted) return;
    final code = cleanInvitationCode(text);
    setState(() {
      _code.text = isInvitationCodeComplete(code) ? code : '';
      _error = isInvitationCodeComplete(code) ? null : 'Belum ada kode undangan yang disalin.';
    });
  }

  Future<void> _join() async {
    if (_busy) return;
    final code = _code.text;
    if (!isInvitationCodeComplete(code)) return setState(() => _error = 'Kode undangan terdiri dari 10 huruf dan angka.');
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final w = await Services.of(context).account.acceptInvitation(code);
      if (!mounted) return;
      unawaited(HapticFeedback.mediumImpact());
      unawaited(Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute<void>(builder: (_) => JoinedScreen(wallet: w)),
        (r) => r.isFirst,
      ));
    } on ApiFailure catch (e) {
      if (mounted) setState(() => _error = e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Gabung saldo bersama')),
        body: PageBody(
          children: [
            Text('Masukkan kode undangan', style: Theme.of(context).textTheme.headlineSmall),
            TextField(
              controller: _code,
              autofocus: true,
              enabled: !_busy,
              autocorrect: false,
              keyboardType: TextInputType.visiblePassword,
              textCapitalization: TextCapitalization.characters,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: 2),
              inputFormatters: [invitationCodeFormatter],
              decoration: const InputDecoration(hintText: 'K7Q2 M9XT 4H'),
              onChanged: (_) => setState(() => _error = null),
              onSubmitted: (_) => _join(),
            ),
            if (_error != null) StatusBanner(tone: Tone.error, title: _error!),
            BusyButton(label: 'Gabung', busy: _busy, onPressed: _join),
            BusyButton(label: 'Tempel kode', icon: Icons.copy, primary: false, onPressed: _busy ? null : _paste),
            const Note('Kodenya dibuat pemilik saldo lewat Tambah anggota.'),
          ],
        ),
      );
}

/// Setelah bergabung, langkah yang tersisa hanya membuat QR kendaraan sendiri.
class JoinedScreen extends StatefulWidget {
  const JoinedScreen({super.key, required this.wallet});

  final Wallet wallet;

  @override
  State<JoinedScreen> createState() => _JoinedScreenState();
}

class _JoinedScreenState extends State<JoinedScreen> {
  bool _busy = false;

  Future<void> _qr() async {
    final w = widget.wallet;
    if (!w.qrActive) {
      setState(() => _busy = true);
      try {
        await Services.of(context).account.createQr(w.id);
      } on ApiFailure catch (e) {
        if (mounted) showMessage(context, e.userMessage);
        return;
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      if (!mounted) return;
    }
    unawaited(Navigator.pushReplacement(context, MaterialPageRoute<void>(builder: (_) => VehicleQrScreen(wallet: w))));
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.wallet;
    return Scaffold(
      appBar: AppBar(title: const Text('Saldo bersama')),
      body: PageBody(
        children: [
          const JoinedHero(title: 'Anda sudah bergabung', text: 'Tinggal satu langkah: buat QR kendaraan Anda sendiri.'),
          SharedBalanceCard(
            title: rupiah(w.balance),
            subtitle: 'Saldo bersama (${w.members.length} orang)',
            wallet: w,
            bottom: BusyButton(
              label: w.qrActive ? 'Tampilkan QR kendaraan' : 'Buat QR kendaraan saya',
              icon: Icons.qr_code_2,
              busy: _busy,
              onPressed: _qr,
            ),
          ),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Nanti saja')),
        ],
      ),
    );
  }
}
