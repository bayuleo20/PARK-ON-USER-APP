import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../app/widgets.dart';
import '../../core/api_exception.dart';
import '../../core/format.dart';
import '../../data/account_controller.dart';
import '../../data/models.dart';

/// Aksi yang jarang dan berisiko: ganti atau matikan QR, blokir kartu hilang, atur siapa yang memakai saldo.
class ManageScreen extends StatefulWidget {
  const ManageScreen({super.key, required this.walletId});

  final String walletId;

  @override
  State<ManageScreen> createState() => _ManageScreenState();
}

class _ManageScreenState extends State<ManageScreen> {
  bool _busy = false;

  Future<void> _do({
    required String title,
    required String text,
    required String ok,
    required String done,
    required Future<void> Function(AccountController account) action,
    bool leaves = false,
  }) async {
    if (!await confirm(context, title: title, text: text, ok: ok) || !mounted) return;
    setState(() => _busy = true);
    try {
      await action(Services.of(context).account);
      if (!mounted) return;
      showMessage(context, done);
      // Sudah keluar dari saldo ini: layarnya tidak berguna lagi.
      if (leaves) Navigator.pop(context);
    } on ApiFailure catch (e) {
      if (mounted) showMessage(context, e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _replaceQr() => _do(
        title: 'Ganti QR?',
        text: 'QR lama langsung tidak berlaku. Pakai ini jika QR sempat terlihat orang lain.',
        ok: 'Ganti',
        done: 'QR baru sudah dibuat. QR lama tidak berlaku lagi.',
        action: (a) => a.createQr(widget.walletId),
      );

  Future<void> _revokeQr() => _do(
        title: 'Matikan QR kendaraan?',
        text: 'QR tidak bisa dipakai sampai Anda membuat QR baru. Kartu tetap bisa dipakai.',
        ok: 'Matikan',
        done: 'QR kendaraan dimatikan.',
        action: (a) => a.revokeQr(widget.walletId),
      );

  Future<void> _block(OwnedCard c) => _do(
        title: 'Blokir kartu ${c.suffix}?',
        text: 'Kartu yang diblokir tidak bisa dipakai lagi. Saldo tetap aman.',
        ok: 'Blokir',
        done: 'Kartu ${c.suffix} diblokir. Saldo tetap aman.',
        action: (a) => a.blockCard(widget.walletId, c.id),
      );

  Future<void> _remove(WalletMember m) => _do(
        title: 'Keluarkan ${m.email}?',
        text: 'QR milik orang ini langsung tidak berlaku. Saldo tidak berubah.',
        ok: 'Keluarkan',
        done: '${m.email} sudah dikeluarkan.',
        action: (a) => a.removeMember(widget.walletId, m.id),
      );

  Future<void> _leave(Wallet w) => _do(
        title: w.isOwner ? 'Hapus kendaraan ini?' : 'Keluar dari saldo ini?',
        text: w.isOwner
            ? 'Hanya bisa jika saldonya kosong dan tidak sedang dipakai.'
            : 'QR Anda untuk ${w.plate} langsung tidak berlaku. Untuk bergabung lagi, Anda perlu undangan baru.',
        ok: w.isOwner ? 'Hapus' : 'Keluar',
        done: '${w.plate} tidak ada lagi di akun Anda.',
        action: (a) => a.removeMember(w.id, w.memberId),
        leaves: true,
      );

  Future<void> _invite(Wallet w) async {
    setState(() => _busy = true);
    try {
      final invitation = await Services.of(context).account.invite(w.id);
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => InvitationScreen(wallet: w, invitation: invitation)),
      );
    } on ApiFailure catch (e) {
      if (mounted) showMessage(context, e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = Services.of(context).account;
    final title = Theme.of(context).textTheme.titleMedium;
    return Scaffold(
      appBar: AppBar(title: const Text('Kelola')),
      body: ListenableBuilder(
        listenable: account,
        builder: (context, _) {
          final v = account.account?.wallet(widget.walletId);
          if (v == null) return const PageBody(children: [Text('Kendaraan ini tidak ada lagi di akun Anda.')]);
          return PageBody(
            children: [
              if (_busy) const LinearProgressIndicator(),
              Center(child: PlateView(v.plate)),
              Text('QR Anda: ${v.qrActive ? 'aktif' : 'mati'}', style: title),
              if (v.qrActive) ...[
                BusyButton(label: 'Ganti QR', primary: false, onPressed: _busy ? null : _replaceQr),
                BusyButton(label: 'Matikan QR', primary: false, onPressed: _busy ? null : _revokeQr),
              ] else
                const Text('Untuk parkir tanpa kartu, tekan Buat QR di daftar kendaraan.'),
              const Divider(height: 24),
              Text('Kartu (${v.activeCards} dari ${v.maxCards} aktif)', style: title),
              Text(
                v.cards.isEmpty
                    ? 'Belum ada kartu. Punya kartu untuk plat ini? Hubungkan dari menu Tambah kendaraan atau kartu.'
                    : v.isOwner
                        ? 'Kartu hilang? Tekan Blokir supaya tidak bisa dipakai orang lain.'
                        : 'Kartu hilang? Minta pemilik saldo memblokirnya.',
              ),
              for (final c in v.cards) _CardTile(c, canBlock: v.isOwner, onBlock: _busy ? null : () => _block(c)),
              const Divider(height: 24),
              Text('Pemakai saldo (${v.members.length} dari ${v.maxMembers})', style: title),
              const Text('Semua orang di daftar ini parkir memakai saldo yang sama, dengan QR masing-masing.'),
              for (final m in v.members)
                _MemberTile(m, onRemove: v.isOwner && !m.isYou && !_busy ? () => _remove(m) : null),
              if (v.isOwner && v.members.length < v.maxMembers)
                BusyButton(
                  label: 'Undang orang lain',
                  icon: Icons.group_add_outlined,
                  primary: false,
                  onPressed: _busy ? null : () => _invite(v),
                ),
              const Divider(height: 24),
              TextButton(
                style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                onPressed: _busy ? null : () => _leave(v),
                child: Text(v.isOwner ? 'Hapus kendaraan ini' : 'Keluar dari saldo ini'),
              ),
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
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const Icon(Icons.person_outline),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(member.isYou ? 'Anda' : member.email, style: Theme.of(context).textTheme.titleMedium),
                    Note(member.isOwner ? 'Pemilik saldo' : 'Anggota'),
                  ],
                ),
              ),
              if (onRemove != null) OutlinedButton(onPressed: onRemove, child: const Text('Keluarkan')),
            ],
          ),
        ),
      );
}

/// Kode undangan yang baru dibuat. Tidak disimpan di HP dan tidak bisa ditampilkan ulang.
class InvitationScreen extends StatelessWidget {
  const InvitationScreen({super.key, required this.wallet, required this.invitation});

  final Wallet wallet;
  final Invitation invitation;

  Future<void> _share(BuildContext context) async {
    try {
      await Services.of(context).qrTools.shareText(
            'Pakai saldo parkir Park-On saya untuk ${wallet.plate}. Buka app Park-On, masuk ke akun, pilih '
            'Pakai kode undangan, lalu ketik: ${invitation.code}',
          );
    } on ApiFailure catch (e) {
      if (context.mounted) showMessage(context, e.userMessage);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Undang orang lain')),
        body: PageBody(
          children: [
            Text('Kode undangan untuk ${wallet.plate}', textAlign: TextAlign.center),
            SelectableText(
              invitation.code,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(letterSpacing: 2),
            ),
            Text(
              'Berlaku untuk satu orang, sampai ${shortDate(invitation.expiresAt)} pukul '
              '${clockTime(invitation.expiresAt)}.',
              textAlign: TextAlign.center,
            ),
            BusyButton(label: 'Bagikan kode', icon: Icons.ios_share, onPressed: () => _share(context)),
            BusyButton(
              label: 'Salin kode',
              icon: Icons.copy,
              primary: false,
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: invitation.code));
                if (context.mounted) showMessage(context, 'Kode disalin.');
              },
            ),
            const StatusBanner(
              tone: Tone.warning,
              title: 'Kirim hanya ke orang yang Anda percaya',
              text: 'Orang yang bergabung bisa parkir memakai saldo ini. Anda bisa mengeluarkannya kapan saja.',
            ),
          ],
        ),
      );
}

class _CardTile extends StatelessWidget {
  const _CardTile(this.card, {required this.canBlock, required this.onBlock});

  final OwnedCard card;
  final bool canBlock;
  final VoidCallback? onBlock;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(card.isActive ? Icons.credit_card : Icons.credit_card_off),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('•••• ${card.suffix}', style: Theme.of(context).textTheme.titleMedium),
                    if (card.assignedAt != null) Note('Didaftarkan ${shortDate(card.assignedAt!)}'),
                  ],
                ),
              ),
              if (card.isActive && canBlock)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                  onPressed: onBlock,
                  child: const Text('Blokir'),
                )
              else if (!card.isActive)
                Text(card.status == 'lost' ? 'Hilang' : 'Diblokir'),
            ],
          ),
        ),
      );
}
