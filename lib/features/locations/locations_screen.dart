import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/open_link.dart';
import '../../app/services.dart';
import '../../app/widgets.dart';
import '../../core/api_exception.dart';
import '../../data/models.dart';

/// Daftar lokasi parkir Park-On per daerah. Bisa dibuka tanpa masuk.
class LocationsScreen extends StatefulWidget {
  const LocationsScreen({super.key});

  @override
  State<LocationsScreen> createState() => _LocationsScreenState();
}

class _LocationsScreenState extends State<LocationsScreen> {
  List<ParkingLocation>? _locations;
  ApiFailure? _error;
  String _search = '';

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final list = await Services.of(context).tickets.locations();
      if (mounted) setState(() => _locations = list);
    } on ApiFailure catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Lokasi parkir')),
        body: PageBody(onRefresh: _load, children: _content()),
      );

  List<Widget> _content() {
    final all = _locations;
    if (_error != null) return [LoadError(error: _error!, onRetry: _load)];
    if (all == null) {
      return const [Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator()))];
    }
    if (all.isEmpty) return const [Text('Belum ada lokasi parkir Park-On yang aktif.')];

    final areas = <String, List<ParkingLocation>>{};
    for (final l in all) {
      if (l.matches(_search)) (areas[l.areaName] ??= []).add(l);
    }
    return [
      TextField(
        decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Cari nama lokasi atau daerah'),
        onChanged: (v) => setState(() => _search = v),
      ),
      if (areas.isEmpty) const Text('Lokasi tidak ditemukan. Coba kata lain.'),
      for (final MapEntry(key: area, value: items) in areas.entries) ...[
        Text(area, style: Theme.of(context).textTheme.titleMedium),
        Card(
          child: Column(
            children: [
              for (final (i, l) in items.indexed) ...[
                if (i > 0) const Divider(indent: 16, endIndent: 16),
                _LocationTile(l),
              ],
            ],
          ),
        ),
      ],
    ];
  }
}

class _LocationTile extends StatelessWidget {
  const _LocationTile(this.location);

  final ParkingLocation location;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final maps = location.mapsLink;
    return ListTile(
      minTileHeight: 72,
      leading: Icon(Icons.place_outlined, size: 30, color: scheme.primary),
      title: Text(location.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Text(
            [?location.kindLabel, location.tenantName].join(' · '),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          if (maps != null)
            Text('Buka di Maps', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: scheme.primary)),
        ],
      ),
      onTap: maps == null
          ? null
          : () => openLink(context, maps, failure: 'Peta tidak bisa dibuka di HP ini.'),
    );
  }
}
