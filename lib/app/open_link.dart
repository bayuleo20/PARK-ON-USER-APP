import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'widgets.dart';

/// Buka [link] di app lain (WhatsApp, Maps). [failure] tampil jika HP tidak bisa membukanya.
Future<void> openLink(BuildContext context, Uri link, {required String failure}) async {
  final opened = await launchUrl(link, mode: LaunchMode.externalApplication).catchError((_) => false);
  if (!opened && context.mounted) showMessage(context, failure);
}
