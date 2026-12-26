import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../features/home/home_screen.dart';
import '../features/home/welcome_screen.dart';
import '../features/intro/intro_screen.dart';
import '../features/login/login_screen.dart';
import 'services.dart';
import 'splash.dart';
import 'theme.dart';
import 'widgets.dart';

class ParkOnUserApp extends StatefulWidget {
  const ParkOnUserApp({super.key});

  @override
  State<ParkOnUserApp> createState() => _ParkOnUserAppState();
}

class _ParkOnUserAppState extends State<ParkOnUserApp> {
  final _navigator = GlobalKey<NavigatorState>();
  late final Services _services = Services.of(context);
  StreamSubscription<String?>? _sub;
  AppLifecycleListener? _lifecycle;
  bool _ready = false;
  String? _endMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    _sub = _services.auth.sessionEnded.listen(_onSessionEnded);
    final Services(:auth, :account, :tickets, :cards, :introSeen) = _services;
    await Future.wait([auth.load(), tickets.load(), cards.load(), introSeen.load()]);
    // Bukan pengguna baru, mis. app diperbarui dari versi sebelum ada slide.
    if (auth.isLoggedIn || [tickets.upcoming, tickets.past, tickets.orders, cards.orders].any((l) => l.isNotEmpty)) {
      unawaited(introSeen.mark());
    }
    if (auth.isLoggedIn) await account.loadCache();
    if (!mounted) return;
    setState(() => _ready = true);
    unawaited(_services.tickets.syncOrders());
    unawaited(_services.tickets.refreshToday());
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(_services.tickets.refreshToday()));
    unawaited(_services.cards.syncOrders());
  }

  Future<void> _onSessionEnded(String? message) async {
    _navigator.currentState?.popUntil((r) => r.isFirst);
    setState(() => _endMessage = message);
    await _services.account.clear();
  }

  void _onLoggedIn() {
    _navigator.currentState?.popUntil((r) => r.isFirst);
    setState(() => _endMessage = null);
  }

  void _closeIntro({bool register = false}) {
    setState(() => unawaited(_services.introSeen.mark()));
    if (!register) return;
    unawaited(_navigator.currentState?.push(
      MaterialPageRoute<void>(builder: (_) => LoginScreen(onLoggedIn: _onLoggedIn)),
    ));
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    _lifecycle?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Park-On',
        navigatorKey: _navigator,
        debugShowCheckedModeBanner: false,
        theme: buildParkOnTheme(),
        darkTheme: buildParkOnTheme(brightness: Brightness.dark),
        locale: const Locale('id'),
        supportedLocales: const [Locale('id')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (_, child) => DismissKeyboardOnTapOutside(
          child: SplashOverlay(ready: _ready, child: child!),
        ),
        home: !_ready
            ? const Scaffold(backgroundColor: ParkOnColors.brand)
            : _services.auth.isLoggedIn
                ? const HomeScreen()
                : _services.introSeen.value
                    ? WelcomeScreen(notice: _endMessage, onLoggedIn: _onLoggedIn)
                    : IntroScreen(onRegister: () => _closeIntro(register: true), onSkip: _closeIntro),
      );
}
