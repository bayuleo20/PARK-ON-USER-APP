import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/plate_input.dart';
import '../../app/services.dart';
import '../../app/widgets.dart';
import '../../core/api_exception.dart';
import '../../core/format.dart';
import '../../data/account_controller.dart';
import '../../data/models.dart';
import '../card/card_tap_panel.dart';

/// Tiga cara menambah kendaraan ke akun.
class AddChoices extends StatelessWidget {
  const AddChoices({super.key});

  @override
  Widget build(BuildContext context) {
    void open(Widget page) => unawaited(Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        ChoiceCard(
          icon: Icons.directions_car_outlined,
          title: 'Tambah kendaraan',
          text: 'Ketik plat, lalu parkir pakai QR di HP.',
          onTap: () => open(const AddVehicleScreen()),
        ),
        ChoiceCard(
          icon: Icons.contactless_outlined,
          title: 'Hubungkan kartu',
          text: 'Sudah punya kartu Park-On? Tempelkan supaya saldonya muncul di sini.',
          onTap: () => open(const LinkCardScreen()),
        ),
        ChoiceCard(
          icon: Icons.group_add_outlined,
          title: 'Pakai kode undangan',
          text: 'Ikut memakai saldo keluarga atau teman.',
          onTap: () => open(const JoinScreen()),
        ),
      ],
    );
  }
}

class AddScreen extends StatelessWidget {
  const AddScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Tambah kendaraan atau kartu')),
        body: const PageBody(children: [AddChoices()]),
      );
}

/// Jalankan permintaan yang menambah kendaraan, lalu kembali ke daftar kendaraan bila berhasil.
mixin _AddWallet<T extends StatefulWidget> on State<T> {
  bool busy = false;
  String? error;

  Future<void> submit(Future<Wallet?> Function(AccountController account) action, String Function(Wallet w) done) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final w = await action(Services.of(context).account);
      if (w == null || !mounted) return;
      showMessage(context, done(w));
      Navigator.popUntil(context, (r) => r.isFirst);
    } on ApiFailure catch (e) {
      if (mounted) setState(() => error = e.userMessage);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
}

class AddVehicleScreen extends StatefulWidget {
  const AddVehicleScreen({super.key});

  @override
  State<AddVehicleScreen> createState() => _AddVehicleScreenState();
}

class _AddVehicleScreenState extends State<AddVehicleScreen> with _AddWallet {
  final _plate = PlateController();
  VehicleType? _type;

  @override
  void dispose() {
    _plate.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final plate = cleanPlate(_plate.text);
    final type = _type;
    if (plate.length < 3 || type == null) {
      return setState(() => error = plate.length < 3 ? 'Isi plat nomor.' : 'Pilih jenis kendaraan.');
    }
    FocusScope.of(context).unfocus();
    await submit((a) => a.addVehicle(plate, type), (w) => '${w.plate} ditambahkan. Isi saldo sebelum parkir.');
  }

  @override
  Widget build(BuildContext context) {
    final title = Theme.of(context).textTheme.titleMedium;
    return Scaffold(
      appBar: AppBar(title: const Text('Tambah kendaraan')),
      body: PageBody(
        children: [
          Text('Plat nomor', style: title),
          PlateField(
            controller: _plate,
            enabled: !busy,
            onChanged: (_) => setState(() => error = null),
            onSubmitted: () => FocusScope.of(context).unfocus(),
          ),
          Text('Jenis kendaraan', style: title),
          for (final t in VehicleType.values)
            Semantics(
              selected: _type == t,
              child: BusyButton(
                label: t.label,
                primary: _type == t,
                onPressed: busy
                    ? null
                    : () => setState(() {
                          _type = t;
                          error = null;
                        }),
              ),
            ),
          const Note(
            'Petugas mencocokkan plat dan jenis kendaraan di lokasi, jadi pastikan sama dengan kendaraan Anda. '
            'Saldo mulai dari Rp0.',
          ),
          if (error != null) StatusBanner(tone: Tone.error, title: error!),
          BusyButton(label: 'Tambahkan', busy: busy, onPressed: _add),
        ],
      ),
    );
  }
}

class LinkCardScreen extends StatefulWidget {
  const LinkCardScreen({super.key});

  @override
  State<LinkCardScreen> createState() => _LinkCardScreenState();
}

class _LinkCardScreenState extends State<LinkCardScreen> with _AddWallet {
  Future<void> _link(String uid) => submit(
        (account) async {
          try {
            return await account.linkCard(uid);
          } on ApiException catch (e) {
            if (e.code != 'merge_required') rethrow;
          }
          if (!mounted) return null;
          final ok = await confirm(
            context,
            title: 'Gabungkan saldo?',
            text: 'Akun Anda sudah punya saldo untuk plat kartu ini. Saldo kartu akan digabung ke saldo itu dan '
                'tidak bisa dipisah lagi.',
            ok: 'Gabungkan',
          );
          return ok ? await account.linkCard(uid, merge: true) : null;
        },
        (w) => 'Kartu terhubung ke ${w.plate}. Saldo ${rupiah(w.balance)}.',
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Hubungkan kartu')),
        body: PageBody(
          children: [
            CardTapPanel(
              busy: busy,
              onCard: _link,
              unsupportedText: 'Masuk ke akun Anda dari HP lain yang punya NFC, lalu hubungkan kartunya di sana. '
                  'Setelah itu saldonya muncul juga di HP ini.',
            ),
            if (error != null) StatusBanner(tone: Tone.error, title: error!),
            const Note(
              'Kartu tetap bisa dipakai seperti biasa. Satu kartu hanya bisa terhubung ke satu akun; '
              'orang lain bisa ikut memakai saldonya lewat undangan.',
            ),
          ],
        ),
      );
}

class JoinScreen extends StatefulWidget {
  const JoinScreen({super.key});

  @override
  State<JoinScreen> createState() => _JoinScreenState();
}

class _JoinScreenState extends State<JoinScreen> with _AddWallet {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    final code = _code.text.trim();
    if (code.isEmpty) return setState(() => error = 'Isi kode undangan.');
    await submit((a) => a.acceptInvitation(code), (w) => 'Anda sekarang bisa memakai saldo ${w.plate}.');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Pakai kode undangan')),
        body: PageBody(
          children: [
            const Text('Minta kode dari pemilik saldo. Pemilik membuatnya di menu Kelola.'),
            TextField(
              controller: _code,
              autofocus: true,
              enabled: !busy,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.characters,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: 2),
              inputFormatters: [
                LengthLimitingTextInputFormatter(20),
                TextInputFormatter.withFunction((_, v) => v.copyWith(text: v.text.toUpperCase())),
              ],
              decoration: const InputDecoration(labelText: 'Kode undangan', hintText: 'K7Q2-M9XT-4H'),
              onSubmitted: (_) => _join(),
            ),
            if (error != null) StatusBanner(tone: Tone.error, title: error!),
            BusyButton(label: 'Gabung', busy: busy, onPressed: _join),
          ],
        ),
      );
}
