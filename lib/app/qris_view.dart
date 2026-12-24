import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api_exception.dart';
import '../core/format.dart';
import '../data/payment_orders.dart';
import 'qris_card.dart';
import 'services.dart';
import 'widgets.dart';

/// Layar QRIS: tampilkan QR, pantau statusnya ke server, dan panggil [onPaid] begitu lunas.
/// Berhasil atau tidaknya pembayaran hanya ditentukan server, tidak pernah dari tombol di layar ini.
class QrisView extends StatefulWidget {
  const QrisView({super.key, required this.payment, required this.afterPaid, required this.onPaid, required this.onClosed});

  final QrisPayment payment;

  /// Yang terjadi setelah lunas, supaya pembayar tahu QRIS ini bukan hasil akhirnya.
  final String afterPaid;

  /// Ambil hasil akhir (karcis atau saldo) lalu ganti layar. Boleh gagal; pengguna bisa mencoba lagi.
  final Future<void> Function() onPaid;

  /// Batal, gagal, atau waktu habis: pesanan ini tidak dilanjutkan.
  final Future<void> Function() onClosed;

  static const pollInterval = Duration(seconds: 4);

  @override
  State<QrisView> createState() => _QrisViewState();
}

class _QrisViewState extends State<QrisView> {
  late final AppLifecycleListener _lifecycle;
  Timer? _timer;
  PaymentStatus _status = PaymentStatus.pending;
  bool _checking = false;
  bool _finishing = false;

  /// Pemeriksaan status terakhir gagal (mis. tanpa sinyal). Dicoba lagi terus.
  ApiFailure? _checkError;
  ApiFailure? _finishError;

  @override
  void initState() {
    super.initState();
    // Kembali dari aplikasi e-wallet: langsung cek, jangan tunggu giliran berikutnya.
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(_check()));
    _timer = Timer.periodic(QrisView.pollInterval, (_) => unawaited(_check()));
    unawaited(_check());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    if (_checking || _status != PaymentStatus.pending) return;
    _checking = true;
    try {
      final s = await Services.of(context).tickets.paymentStatus(widget.payment.id);
      if (!mounted) return;
      setState(() {
        _status = s;
        _checkError = null;
      });
      if (s != PaymentStatus.pending) _timer?.cancel();
      if (s == PaymentStatus.paid) unawaited(_finish());
    } on ApiFailure catch (e) {
      if (mounted) setState(() => _checkError = e);
    } finally {
      _checking = false;
    }
  }

  Future<void> _finish() async {
    if (_finishing) return;
    setState(() {
      _finishing = true;
      _finishError = null;
    });
    try {
      await widget.onPaid();
    } on ApiFailure catch (e) {
      if (mounted) setState(() => _finishError = e);
    } finally {
      if (mounted) setState(() => _finishing = false);
    }
  }

  Future<void> _cancel() async {
    final yes = await confirm(
      context,
      title: 'Batalkan pembayaran?',
      text: 'Jangan batalkan jika Anda sudah membayar.',
      ok: 'Batalkan pembayaran',
    );
    // Lunas selagi pertanyaan terbuka: hasilnya sedang diambil, jangan dibuang.
    if (yes && mounted && _status != PaymentStatus.paid) await widget.onClosed();
  }

  Future<void> _copyUrl() async {
    await Clipboard.setData(ClipboardData(text: widget.payment.qrUrl!));
    if (mounted) showMessage(context, 'Alamat QRIS disalin.');
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: switch (_status) {
          PaymentStatus.pending => _pending(context),
          PaymentStatus.paid => _paid(context),
          PaymentStatus.failed || PaymentStatus.expired => _closed(),
        },
      );

  List<Widget> _pending(BuildContext context) {
    final p = widget.payment;
    final text = Theme.of(context).textTheme;
    return [
      Text(rupiah(p.amount), textAlign: TextAlign.center, style: text.headlineMedium),
      QrisCard(p.qrString, label: 'QRIS ${rupiah(p.amount)}'),
      const Text('Scan dengan aplikasi bank atau e-wallet.', textAlign: TextAlign.center),
      if (p.expiresAt != null)
        Text(
          'Bayar sebelum pukul ${clockTime(p.expiresAt!)}',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
      if (_checkError == null)
        StatusBanner(tone: Tone.info, title: 'Menunggu pembayaran…', text: widget.afterPaid)
      else
        StatusBanner(
          tone: Tone.warning,
          title: 'Status pembayaran belum bisa dicek',
          text: '${_checkError!.userMessage} Jika sudah membayar, jangan membayar lagi.',
        ),
      if (p.isSandbox)
        StatusBanner(
          tone: Tone.warning,
          title: 'Uji coba: jangan dibayar dengan aplikasi bank atau e-wallet sungguhan',
          text: 'Salin alamat QRIS ini, lalu tempel di simulator QRIS Midtrans.',
          action: TextButton.icon(
            onPressed: _copyUrl,
            icon: const Icon(Icons.copy),
            label: const Text('Salin alamat QRIS'),
          ),
        ),
      const Note(
        'Bayar dari HP ini? Ambil tangkapan layar, lalu unggah di menu QRIS aplikasi bank atau e-wallet Anda. '
        'Setelah membayar, buka lagi app ini.',
        center: true,
      ),
      TextButton(onPressed: _cancel, child: const Text('Batalkan')),
    ];
  }

  List<Widget> _paid(BuildContext context) => [
        Text('Pembayaran diterima', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
        if (_finishError == null)
          const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
        else ...[
          StatusBanner(
            tone: Tone.warning,
            title: 'Hasilnya belum bisa ditampilkan. Jangan membayar lagi.',
            text: _finishError!.userMessage,
          ),
          BusyButton(label: 'Coba lagi', busy: _finishing, onPressed: _finish),
        ],
      ];

  List<Widget> _closed() => [
        StatusBanner(
          tone: Tone.warning,
          title: _status == PaymentStatus.expired ? 'Waktu pembayaran habis' : 'Pembayaran tidak berhasil',
          text: 'QRIS tadi sudah tidak berlaku. Silakan buat pembayaran baru.',
        ),
        BusyButton(label: 'Buat pembayaran baru', onPressed: widget.onClosed),
      ];
}

/// Pembayaran yang belum selesai, dengan tombol untuk membuka lagi QRIS-nya.
class PendingPaymentBanner extends StatelessWidget {
  const PendingPaymentBanner({super.key, required this.title, required this.order, required this.onOpen});

  final String title;
  final PaymentOrder order;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => StatusBanner(
        tone: Tone.warning,
        title: title,
        text: '${formatPlate(order.plateNo)} · ${rupiah(order.payment.amount)}',
        action: TextButton.icon(onPressed: onOpen, icon: const Icon(Icons.account_balance_wallet_outlined), label: const Text('Lanjutkan')),
      );
}
