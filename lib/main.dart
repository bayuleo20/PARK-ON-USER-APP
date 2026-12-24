import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'app/services.dart';
import 'core/api_transport.dart';
import 'core/auth_service.dart';
import 'core/config.dart';
import 'core/secure_store.dart';
import 'data/account_controller.dart';
import 'data/card_controller.dart';
import 'data/intro_seen.dart';
import 'data/ticket_controller.dart';
import 'device/card_reader.dart';
import 'device/qr_tools.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final config = AppConfig.fromEnvironment();
  final store = PlatformSecureStore();
  final transport = ApiTransport(baseUrl: config.apiBaseUrl, accessKey: config.accessKey);
  final auth = AuthService(transport: transport, store: store);
  runApp(Services(
    config: config,
    auth: auth,
    account: AccountController(auth: auth, store: store),
    cards: CardController(transport: transport, store: store),
    introSeen: IntroSeen(store),
    tickets: TicketController(transport: transport, store: store),
    cardReader: PlatformCardReader(),
    qrTools: PlatformQrTools(),
    child: const ParkOnUserApp(),
  ));
}
