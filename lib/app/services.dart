import 'package:flutter/widgets.dart';

import '../core/auth_service.dart';
import '../core/config.dart';
import '../data/account_controller.dart';
import '../data/card_controller.dart';
import '../data/intro_seen.dart';
import '../data/ticket_controller.dart';
import '../device/card_reader.dart';
import '../device/qr_tools.dart';

/// Dependensi app, disusun di `main.dart` (atau di test) dan dibaca layar lewat [Services.of].
class Services extends InheritedWidget {
  const Services({
    super.key,
    required this.config,
    required this.auth,
    required this.account,
    required this.tickets,
    required this.cards,
    required this.introSeen,
    required this.cardReader,
    required this.qrTools,
    this.clock = DateTime.now,
    required super.child,
  });

  final AppConfig config;
  final AuthService auth;
  final AccountController account;
  final TicketController tickets;
  final CardController cards;
  final IntroSeen introSeen;
  final CardReader cardReader;
  final QrTools qrTools;
  final DateTime Function() clock;

  static Services of(BuildContext context) => context.getInheritedWidgetOfExactType<Services>()!;

  @override
  bool updateShouldNotify(Services oldWidget) => false;
}
