import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../app/theme.dart';
import '../help/account_screen.dart';
import '../locations/locations_screen.dart';
import '../tickets/tickets_screen.dart';
import '../vehicles/vehicles_screen.dart';

/// Kerangka setelah masuk: tiga tab. Saldo dimuat ulang saat app dibuka lagi dari latar belakang.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final AppLifecycleListener _lifecycle;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    final account = Services.of(context).account;
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(account.refresh()));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(account.refresh());
      unawaited(account.syncTopups());
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const ParkOnLogo(onDark: true),
          actions: [
            // Tinggi app bar tetap, jadi huruf besar dibatasi supaya tidak meluber.
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                onPressed: () =>
                    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const LocationsScreen())),
                icon: const Icon(Icons.place_outlined),
                label: const Text('Lokasi parkir'),
              ),
            ),
          ],
        ),
        body: IndexedStack(
          index: _tab,
          children: [
            VehiclesTab(onBuyTicket: () => setState(() => _tab = 1)),
            const TicketsTab(),
            const AccountTab(),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.two_wheeler), label: 'Kendaraan'),
            NavigationDestination(icon: Icon(Icons.confirmation_number_outlined), label: 'Karcis'),
            NavigationDestination(icon: Icon(Icons.person_outline), label: 'Akun'),
          ],
        ),
      );
}
