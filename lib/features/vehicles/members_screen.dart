import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/parking_scene.dart';
import '../../app/services.dart';
import '../../app/theme.dart';
import '../../app/ticket_card.dart';
import '../../app/widgets.dart';
import '../../core/api_exception.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/parking_watch.dart';

/// Lingkaran berisi huruf depan email anggota (sisanya disamarkan server).
class MemberAvatar extends StatelessWidget {
  const MemberAvatar(this.member, {super.key, this.size = 44});

  final WalletMember member;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (bg, fg) =
        member.isOwner ? (ParkOnColors.brand, Colors.white) : (scheme.primaryContainer, scheme.onPrimaryContainer);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
          border: Border.all(color: scheme.surface, width: 2),
        ),
        child: Text(
          member.email.characters.first.toUpperCase(),
          textScaler: TextScaler.noScaling,
          style: TextStyle(color: fg, fontSize: size * .4, fontWeight: FontWeight.w700, height: 1),
        ),
      ),
    );
  }
}

/// Baris anggota di kartu kendaraan: siapa saja yang memakai saldo ini, dan jalan untuk menambahnya.
/// Selama belum ada anggota lain, ketukan langsung membuat undangan tanpa lewat daftar yang isinya satu orang.
class MembersRow extends StatefulWidget {
  const MembersRow(this.wallet, {super.key});

  final Wallet wallet;

  @override
  State<MembersRow> createState() => _MembersRowState();
}

class _MembersRowState extends State<MembersRow> {
  static const _shown = 3;

  bool _busy = false;

  Future<void> _invite() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await openInvitation(context, widget.wallet);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wallet = widget.wallet;
    final members = wallet.members;
    final scheme = Theme.of(context).colorScheme;
    final alone = members.length < 2;
    if (alone && !wallet.isOwner) return const SizedBox.shrink();
    const size = 36.0, step = 26.0;
    final shown = members.take(_shown).toList();
    return Semantics(
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: alone
            ? _invite
            : () => unawaited(
                  Navigator.push(context, MaterialPageRoute<void>(builder: (_) => MembersScreen(walletId: wallet.id))),
                ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: Row(
              spacing: 12,
              children: [
                if (alone)
                  Icon(Icons.group_add_outlined, size: 28, color: scheme.primary)
                else
                  SizedBox(
                    width: size + step * (shown.length - 1),
                    height: size,
                    child: Stack(
                      children: [
                        for (final (i, m) in shown.indexed)
                          Positioned(left: step * i, child: MemberAvatar(m, size: size)),
                      ],
                    ),
                  ),
                Expanded(
                  child: Text(
                    alone ? 'Tambah anggota' : '${members.length} anggota',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
                if (_busy)
                  const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 3))
                else
                  Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Buat kode undangan lalu tampilkan. Selesai begitu layarnya terbuka; kegagalan tampil sebagai pesan.
Future<void> openInvitation(BuildContext context, Wallet w) async {
  try {
    final invitation = await Services.of(context).account.invite(w.id);
    if (!context.mounted) return;
    unawaited(Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => InvitationScreen(wallet: w, invitation: invitation)),
    ));
  } on ApiFailure catch (e) {
    if (context.mounted) showMessage(context, e.userMessage);
  }
}

/// Orang yang memakai satu saldo. Hanya pemilik yang bisa menambah dan mengeluarkan.
class MembersScreen extends StatefulWidget {
  const MembersScreen({super.key, required this.walletId});

  final String walletId;

  @override
  State<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends State<MembersScreen> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } on ApiFailure catch (e) {
      if (mounted) showMessage(context, e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(WalletMember m) async {
    final ok = await confirm(
      context,
      title: 'Keluarkan ${m.email}?',
      text: 'QR kendaraan milik orang ini langsung tidak berlaku. Saldo tidak berubah.',
      ok: 'Keluarkan',
    );
    if (!ok || !mounted) return;
    await _run(() async {
      await Services.of(context).account.removeMember(widget.walletId, m.id);
      if (mounted) showMessage(context, '${m.email} sudah dikeluarkan.');
    });
  }

  @override
  Widget build(BuildContext context) {
    final account = Services.of(context).account;
    return Scaffold(
      appBar: AppBar(title: const Text('Anggota')),
      body: ListenableBuilder(
        listenable: account,
        builder: (context, _) {
          final w = account.account?.wallet(widget.walletId);
          if (w == null) return const PageBody(children: [Text('Kendaraan ini tidak ada lagi di akun Anda.')]);
          return PageBody(
            onRefresh: account.refresh,
            children: [
              Center(child: PlateView(w.plate)),
              const Text('Satu saldo dipakai bersama. Setiap anggota punya QR kendaraan sendiri.', textAlign: TextAlign.center),
              Card(
                child: Column(
                  children: [
                    for (final (i, m) in w.members.indexed) ...[
                      if (i > 0) Divider(height: 1, indent: 72, color: context.tones.outline),
                      _MemberTile(m, onRemove: w.isOwner && !m.isYou && !_busy ? () => _remove(m) : null),
                    ],
                  ],
                ),
              ),
              if (w.isOwner && w.members.length < w.maxMembers)
                BusyButton(
                  label: 'Tambah anggota',
                  icon: Icons.group_add_outlined,
                  busy: _busy,
                  onPressed: () => _run(() => openInvitation(context, w)),
                )
              else if (w.isOwner)
                Text('Sudah penuh, paling banyak ${w.maxMembers} orang.', textAlign: TextAlign.center),
            ],
          );
        },
      ),
    );
  }
}

class _MemberTile extends StatelessWidget {
  const _MemberTile(this.member, {required this.onRemove});

  final WalletMember member;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          spacing: 12,
          children: [
            MemberAvatar(member),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Spasi nol lebar: email panjang turun baris di depan @, bukan di tengah kata.
                  Text(member.isYou ? 'Anda' : member.email.replaceFirst('@', '\u200B@'), style: Theme.of(context).textTheme.titleMedium),
                  Note(member.isOwner ? 'Pemilik saldo' : 'Anggota'),
                ],
              ),
            ),
            if (onRemove != null)
              TextButton(
                style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                onPressed: onRemove,
                child: const Text('Keluarkan'),
              ),
          ],
        ),
      );
}

/// Kode undangan yang baru dibuat. Tidak disimpan di HP dan tidak bisa ditampilkan ulang. Selama layar ini
/// terbuka, server dicek berkala supaya pemilik langsung tahu undangannya sudah dipakai.
class InvitationScreen extends StatefulWidget {
  const InvitationScreen({super.key, required this.wallet, required this.invitation});

  final Wallet wallet;
  final Invitation invitation;

  @override
  State<InvitationScreen> createState() => _InvitationScreenState();
}

class _InvitationScreenState extends State<InvitationScreen> {
  late final Set<String> _before = {for (final m in widget.wallet.members) m.id};
  late final ParkingPoller _poller;
  WalletMember? _joined;

  @override
  void initState() {
    super.initState();
    _poller = ParkingPoller(_check);
  }

  @override
  void dispose() {
    _poller.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    if (_joined != null) return;
    final account = Services.of(context).account;
    await account.refresh();
    if (!mounted || account.error != null) return;
    for (final m in account.account?.wallet(widget.wallet.id)?.members ?? const <WalletMember>[]) {
      if (_before.contains(m.id)) continue;
      unawaited(HapticFeedback.mediumImpact());
      return setState(() => _joined = m);
    }
  }

  Future<void> _share() async {
    final code = widget.invitation.code;
    try {
      await Services.of(context).qrTools.shareText(
            'Pakai saldo parkir Park-On saya untuk ${widget.wallet.plate}.\n\n'
            'Kode undangan: $code\n\n'
            'Buka Park-On, masuk ke akun, pilih "Gabung saldo bersama", lalu masukkan kodenya. '
            'Berlaku sampai ${_expiry()}.',
          );
    } on ApiFailure catch (e) {
      if (mounted) showMessage(context, e.userMessage);
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.invitation.code));
    if (mounted) showMessage(context, 'Kode disalin.');
  }

  String _expiry() => '${shortDate(widget.invitation.expiresAt)} pukul ${clockTime(widget.invitation.expiresAt)}';

  @override
  Widget build(BuildContext context) {
    final joined = _joined;
    return Scaffold(
      appBar: AppBar(title: const Text('Tambah anggota')),
      body: joined == null ? _invitation(context) : _done(context, joined),
    );
  }

  Widget _invitation(BuildContext context) => PageBody(
        children: [
          SharedBalanceCard(
            title: 'Undangan',
            subtitle: 'Pakai saldo bersama',
            wallet: widget.wallet,
            bottom: Column(
              spacing: 6,
              children: [
                const Text('Kode undangan', style: TextStyle(fontSize: 16)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    widget.invitation.code,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontSize: 34, letterSpacing: 2),
                  ),
                ),
                Text('Untuk 1 orang, sampai ${_expiry()}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 14)),
              ],
            ),
          ),
          BusyButton(label: 'Kirim undangan', icon: Icons.ios_share, onPressed: _share),
          BusyButton(label: 'Salin kode', icon: Icons.copy, primary: false, onPressed: _copy),
          const Note('Kirim hanya ke orang yang Anda percaya, karena kode ini membuka saldo Anda.'),
        ],
      );

  Widget _done(BuildContext context, WalletMember m) {
    final members = Services.of(context).account.account?.wallet(widget.wallet.id)?.members ?? const <WalletMember>[];
    return PageBody(
      children: [
        const SizedBox(height: 24),
        JoinedHero(title: 'Anggota bertambah', text: '${m.email} sekarang bisa memakai saldo ${widget.wallet.plate}.'),
        Center(
          child: Wrap(spacing: 4, runSpacing: 4, children: [for (final x in members) MemberAvatar(x, size: 52)]),
        ),
        const SizedBox(height: 8),
        BusyButton(label: 'Selesai', onPressed: () => Navigator.pop(context)),
      ],
    );
  }
}

/// Centang besar dan judul, dipakai saat undangan berhasil di kedua sisi.
class JoinedHero extends StatelessWidget {
  const JoinedHero({super.key, required this.title, required this.text});

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: Column(
          spacing: 8,
          children: [
            Icon(Icons.check_circle, size: 88, color: context.tones.success),
            Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
            Text(text, textAlign: TextAlign.center),
          ],
        ),
      );
}

/// Kartu bergambar parkir untuk undangan dan saldo yang baru diikuti.
class SharedBalanceCard extends StatelessWidget {
  const SharedBalanceCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.wallet,
    required this.bottom,
  });

  final String title;
  final String subtitle;
  final Wallet wallet;
  final Widget bottom;

  @override
  Widget build(BuildContext context) => PerforatedCard(
        color: Theme.of(context).colorScheme.surface,
        line: context.tones.outline,
        top: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ParkingHeader(title: title, subtitle: subtitle, type: wallet.type),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
              child: Center(child: PlateView(wallet.plate)),
            ),
          ],
        ),
        bottom: Padding(padding: const EdgeInsets.fromLTRB(20, 20, 20, 20), child: bottom),
      );
}
