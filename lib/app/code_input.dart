import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

const _length = 10;
final _pattern = RegExp(r'\b([0-9A-Z]{4})-([0-9A-Z]{4})-([0-9A-Z]{2})\b');

/// Kode undangan dari teks bebas, mis. seluruh pesan WhatsApp yang ditempel. Tanpa tanda hubung.
String cleanInvitationCode(String text) {
  final upper = text.toUpperCase();
  final m = _pattern.firstMatch(upper);
  if (m != null) return '${m[1]}${m[2]}${m[3]}';
  final code = upper.replaceAll(RegExp('[^0-9A-Z]'), '');
  return code.length > _length ? code.substring(0, _length) : code;
}

bool isInvitationCodeComplete(String code) => code.length == _length;

/// Isi tanpa tanda hubung; jaraknya hanya digambar, dengan alasan yang sama dengan `PlateController`.
class InvitationCodeController extends TextEditingController {
  @override
  TextSpan buildTextSpan({required BuildContext context, TextStyle? style, required bool withComposing}) {
    final gap = TextStyle(letterSpacing: (style?.letterSpacing ?? 0) + (style?.fontSize ?? 16) * 0.5);
    return TextSpan(
      style: style,
      children: [
        for (var i = 0; i < text.length; i++)
          TextSpan(text: text[i], style: (i == 3 || i == 7) && i < text.length - 1 ? gap : null),
      ],
    );
  }
}

final invitationCodeFormatter = TextInputFormatter.withFunction((_, v) {
  final code = cleanInvitationCode(v.text);
  return code.length == v.text.length
      ? v.copyWith(text: code)
      : TextEditingValue(text: code, selection: TextSelection.collapsed(offset: code.length));
});
