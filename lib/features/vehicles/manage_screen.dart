import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../app/widgets.dart';
import '../../core/api_exception.dart';
import '../../core/format.dart';
import '../../data/account_controller.dart';
import '../../data/models.dart';

/// Aksi yang jarang dan berisiko: ganti atau matikan QR, blokir kartu hilang.
class ManageScreen extends StatefulWidget {
  const ManageScreen({super.key, required this.vehicleId});

  final String vehicleId;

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
  }) async {
    if (!await confirm(context, title: title, text: text, ok: ok) || !mounted) return;
    setState(() => _busy = true);
    try {
      await action(Services.of(context).account);
      if (mounted) showMessage(context, done);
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
        action: (a) => a.createQr(widget.vehicleId),
      );

  Future<void> _revokeQr() => _do(
        title: 'Matikan QR kendaraan?',
        text: 'QR tidak bisa dipakai sampai Anda membuat QR baru. Kartu tetap bisa dipakai.',
        ok: 'Matikan',
        done: 'QR kendaraan dimatikan.',
        action: (a) => a.revokeQr(widget.vehicleId),
      );

  Future<void> _block(OwnedCard c) => _do(
        title: 'Blokir kartu ${c.suffix}?',
        text: 'Kartu yang diblokir tidak bisa dipakai lagi. Saldo tetap aman di plat.',
        ok: 'Blokir',
        done: 'Kartu ${c.suffix} diblokir. Saldo tetap aman di plat.',
        action: (a) => a.blockCard(widget.vehicleId, c.id),
      );

  @override
  Widget build(BuildContext context) {
    final account = Services.of(context).account;
    final title = Theme.of(context).textTheme.titleMedium;
    return Scaffold(
      appBar: AppBar(title: const Text('Kelola kartu dan QR')),
      body: ListenableBuilder(
        listenable: account,
        builder: (context, _) {
          final v = account.account?.vehicle(widget.vehicleId);
          if (v == null) return const PageBody(children: [Text('Kendaraan ini tidak ada lagi di akun Anda.')]);
          return PageBody(
            children: [
              if (_busy) const LinearProgressIndicator(),
              Center(child: PlateView(v.plate)),
              Text('QR kendaraan: ${v.qrActive ? 'aktif' : 'mati'}', style: title),
              if (v.qrActive) ...[
                BusyButton(label: 'Ganti QR', primary: false, onPressed: _busy ? null : _replaceQr),
                BusyButton(label: 'Matikan QR', primary: false, onPressed: _busy ? null : _revokeQr),
              ] else
                const Text('Untuk parkir tanpa kartu, tekan Buat QR di daftar kendaraan.'),
              const Divider(height: 24),
              Text('Kartu (${v.activeCards} dari ${v.maxCards} aktif)', style: title),
              Text(
                v.cards.isEmpty
                    ? 'Belum ada kartu. Kartu didaftarkan di petugas parkir.'
                    : 'Kartu hilang? Tekan Blokir supaya tidak bisa dipakai orang lain.',
              ),
              for (final c in v.cards) _CardTile(c, onBlock: _busy ? null : () => _block(c)),
            ],
          );
        },
      ),
    );
  }
}

class _CardTile extends StatelessWidget {
  const _CardTile(this.card, {required this.onBlock});

  final OwnedCard card;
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
              if (card.isActive)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                  onPressed: onBlock,
                  child: const Text('Blokir'),
                )
              else
                Text(card.status == 'lost' ? 'Hilang' : 'Diblokir'),
            ],
          ),
        ),
      );
}
