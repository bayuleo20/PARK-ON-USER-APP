import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/plate_input.dart';
import '../../app/services.dart';
import '../../app/qris_card.dart';
import '../../app/widgets.dart';
import '../../core/api_exception.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import 'ticket_payment_screen.dart';
import 'ticket_screen.dart';

/// Beli karcis harian, satu pertanyaan per layar supaya mudah diikuti semua kalangan.
class BuyTicketScreen extends StatefulWidget {
  const BuyTicketScreen({super.key});

  @override
  State<BuyTicketScreen> createState() => _BuyTicketScreenState();
}

const _steps = ['Lokasi', 'Kendaraan', 'Tanggal', 'Plat nomor', 'Periksa dan bayar'];

/// Karcis bisa dibeli sampai 30 hari ke depan (backend tetap memvalidasi).
const _maxDaysAhead = 30;
const _maxLocationsShown = 30;

class _BuyTicketScreenState extends State<BuyTicketScreen> {
  final _plate = PlateController();
  int _step = 0;
  String _search = '';
  List<ParkingLocation>? _locations;
  ParkingLocation? _location;
  VehicleType? _type;
  DateTime? _date;
  TicketQuote? _quote;
  ApiFailure? _error;
  bool _busy = false;

  /// Naik setiap kali pilihan berubah, supaya harga yang datang terlambat tidak dipakai.
  int _quoteSeq = 0;

  @override
  void initState() {
    super.initState();
    _plate.addListener(() => setState(() {}));
    unawaited(_loadLocations());
  }

  @override
  void dispose() {
    _plate.dispose();
    super.dispose();
  }

  String get _cleanPlate => cleanPlate(_plate.text);

  Future<void> _loadLocations() async {
    setState(() => _error = null);
    try {
      final list = await Services.of(context).tickets.locations();
      if (mounted) setState(() => _locations = list);
    } on ApiFailure catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _loadQuote() async {
    final seq = ++_quoteSeq;
    setState(() {
      _quote = null;
      _error = null;
    });
    if (_location == null || _type == null || _date == null) return;
    try {
      final q = await Services.of(context).tickets.quote(locationId: _location!.id, type: _type!, date: _date!);
      if (mounted && seq == _quoteSeq) setState(() => _quote = q);
    } on ApiFailure catch (e) {
      if (mounted && seq == _quoteSeq) setState(() => _error = e);
    }
  }

  void _go(int step) => setState(() {
        _step = step;
        if (step != 0) _search = '';
      });

  void _back() {
    if (_step == 4) _error = null;
    _go(_step - 1);
  }

  Future<void> _pickDate(DateTime today) async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date ?? today,
      firstDate: today,
      lastDate: DateTime(today.year, today.month, today.day + _maxDaysAhead),
      helpText: 'Pilih tanggal parkir',
    );
    if (d != null && mounted) _setDate(d);
  }

  void _setDate(DateTime d) {
    _date = d;
    unawaited(_loadQuote());
  }

  Future<void> _buy() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await Services.of(context)
          .tickets
          .buy(locationId: _location!.id, type: _type!, date: _date!, plate: _cleanPlate);
      if (!mounted) return;
      await Navigator.pushReplacement(context, MaterialPageRoute<void>(
        builder: (_) => r.order != null ? TicketPaymentScreen(order: r.order!) : TicketScreen(ticket: r.ticket!),
      ));
    } on ApiFailure catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: _step == 0 && !_busy,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && !_busy) _back();
        },
        child: Scaffold(
          appBar: AppBar(title: const Text('Beli karcis')),
          body: PageBody(
            key: ValueKey(_step),
            children: [
              Text(
                'Langkah ${_step + 1} dari ${_steps.length}: ${_steps[_step]}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              LinearProgressIndicator(value: (_step + 1) / _steps.length, minHeight: 6),
              ...switch (_step) {
                0 => _locationStep(),
                1 => _typeStep(),
                2 => _dateStep(),
                3 => _plateStep(),
                _ => _confirmStep(),
              },
            ],
          ),
        ),
      );

  Widget _title(String text) => Text(text, style: Theme.of(context).textTheme.headlineSmall);

  /// Nama lokasi bisa sama di dua pengelola dalam satu daerah: tambahkan nama pengelola.
  String _locationName(ParkingLocation l) =>
      _locations!.where((x) => x.name == l.name && x.areaName == l.areaName).length > 1
          ? '${l.name} (${l.tenantName})'
          : l.name;

  List<Widget> _locationStep() {
    final all = _locations;
    final q = _search.trim().toLowerCase();
    final shown = [
      for (final l in all ?? const <ParkingLocation>[])
        if ('${l.name} ${l.areaName} ${l.tenantName}'.toLowerCase().contains(q)) l,
    ];
    return [
      _title('Di mana Anda parkir?'),
      const Text('Daftar ini hanya berisi lokasi parkir yang dikelola Park-On.'),
      if (_error != null)
        LoadError(error: _error!, onRetry: _loadLocations)
      else if (all == null)
        const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator()))
      else ...[
        TextField(
          decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Ketik nama jalan atau lokasi'),
          onChanged: (v) => setState(() => _search = v),
        ),
        if (shown.isEmpty)
          const Text('Lokasi tidak ditemukan. Coba kata lain, atau tanyakan nama lokasi ke petugas.'),
        for (final l in shown.take(_maxLocationsShown))
          _Option(
            icon: Icons.place_outlined,
            title: _locationName(l),
            subtitle: l.areaName,
            selected: l.id == _location?.id,
            onTap: () {
              _location = l;
              unawaited(_loadQuote());
              _go(1);
            },
          ),
        if (shown.length > _maxLocationsShown) const Note('Masih ada lokasi lain. Ketik namanya untuk mencari.'),
      ],
    ];
  }

  List<Widget> _typeStep() => [
        _title('Kendaraan apa?'),
        for (final t in VehicleType.values)
          _Option(
            icon: switch (t) {
              VehicleType.motor => Icons.two_wheeler,
              VehicleType.mobil => Icons.directions_car,
              VehicleType.trukBus => Icons.directions_bus,
            },
            title: t.label,
            selected: t == _type,
            onTap: () {
              _type = t;
              unawaited(_loadQuote());
              _go(2);
            },
          ),
      ];

  List<Widget> _dateStep() {
    final now = Services.of(context).clock();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final days = _date == null ? null : daysBetween(today, _date!);
    final area = _quote?.areaName ?? _location!.areaName;
    return [
      _title('Kapan dipakai?'),
      _Option(
        icon: Icons.today,
        title: 'Hari ini',
        subtitle: longDate(today),
        selected: days == 0,
        onTap: () => _setDate(today),
      ),
      _Option(
        icon: Icons.event,
        title: 'Besok',
        subtitle: longDate(tomorrow),
        selected: days == 1,
        onTap: () => _setDate(tomorrow),
      ),
      _Option(
        icon: Icons.calendar_month,
        title: 'Tanggal lain',
        subtitle: days != null && days > 1 ? longDate(_date!) : null,
        selected: days != null && days > 1,
        onTap: () => unawaited(_pickDate(today)),
      ),
      if (_date != null) ..._price(),
      Note('Karcis berlaku di semua lokasi Park-On $area pada tanggal itu, pukul 00.00 sampai 23.59.'),
      FilledButton(onPressed: _quote?.accepted ?? false ? () => _go(3) : null, child: const Text('Lanjut')),
    ];
  }

  List<Widget> _price() => [
        if (_error != null)
          LoadError(error: _error!, onRetry: _loadQuote)
        else if (_quote == null)
          const Center(child: CircularProgressIndicator())
        else if (_quote!.accepted)
          Text(
            'Harga karcis: ${rupiah(_quote!.price!)}',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          )
        else
          StatusBanner(tone: Tone.warning, title: ticketOutcomeText(_quote!.outcome)),
      ];

  List<Widget> _plateStep() {
    final ok = _cleanPlate.length >= 3;
    void next() {
      if (ok) _go(4);
    }

    return [
      _title('Ketik plat nomor kendaraan'),
      PlateField(controller: _plate, onSubmitted: next),
      const Note('Contoh: N 1234 AB. Karcis hanya berlaku untuk plat ini dan tidak bisa diubah setelah dibayar.'),
      FilledButton(onPressed: ok ? next : null, child: const Text('Lanjut')),
    ];
  }

  List<Widget> _confirmStep() => [
        _title('Periksa plat nomor'),
        const Text('Salah plat, karcis ditolak petugas.'),
        Center(child: PlateView(formatPlate(_cleanPlate))),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                Text(
                  '${_type!.label} · ${longDate(_date!)}',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                ),
                Text('${_locationName(_location!)}. Berlaku di semua lokasi Park-On ${_quote!.areaName ?? _location!.areaName}.'),
                Text(
                  'Harga karcis: ${rupiah(_quote!.price!)}',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
        const CheckoutNotice.ticket(),
        if (_error != null)
          StatusBanner(
            tone: Tone.error,
            title: _error!.userMessage,
            text: _error is NetworkException
                ? 'Tekan bayar lagi. Pembayaran yang sudah masuk tidak akan ditagih dua kali.'
                : null,
          ),
        BusyButton(label: 'Plat benar, bayar ${rupiah(_quote!.price!)}', trailing: const QrisMark(), busy: _busy, onPressed: _buy),
        BusyButton(label: 'Ubah plat', primary: false, onPressed: _busy ? null : _back),
        const Note.trialPayment(),
      ];
}

/// Tombol pilihan besar.
class _Option extends StatelessWidget {
  const _Option({required this.icon, required this.title, this.subtitle, required this.selected, required this.onTap});

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      button: true,
      child: Card(
        color: selected ? scheme.primaryContainer : null,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: selected ? scheme.primary : scheme.outlineVariant, width: 2),
        ),
        child: ListTile(
          minTileHeight: 64,
          leading: Icon(icon, size: 30, color: scheme.primary),
          title: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          subtitle: subtitle == null ? null : Text(subtitle!, style: Theme.of(context).textTheme.bodyMedium),
          trailing: selected ? Icon(Icons.check_circle, color: scheme.primary) : null,
          onTap: onTap,
        ),
      ),
    );
  }
}
