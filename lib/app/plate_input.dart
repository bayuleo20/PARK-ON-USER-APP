import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Isian plat: huruf besar tanpa spasi. Jarak antarbagian (N 1234 AB) hanya digambar oleh [PlateController].
/// Spasi sungguhan tidak disisipkan saat mengetik, karena teks yang diubah app membuat keyboard Android
/// dimulai ulang dan pindah dari angka ke huruf.
final plateInputFormatters = <TextInputFormatter>[
  FilteringTextInputFormatter.allow(RegExp('[0-9A-Za-z]')),
  TextInputFormatter.withFunction((_, v) => v.copyWith(text: v.text.toUpperCase())),
  // Plat terpanjang: 2 huruf, 4 angka, 3 huruf.
  LengthLimitingTextInputFormatter(9),
];

/// Menampilkan N1234AB dengan jarak seperti plat asli, tanpa pengguna mengetik spasi.
class PlateController extends TextEditingController {
  static final _boundary = RegExp('[A-Z](?=[0-9])|[0-9](?=[A-Z])');

  @override
  TextSpan buildTextSpan({required BuildContext context, TextStyle? style, required bool withComposing}) {
    final gap = TextStyle(letterSpacing: (style?.letterSpacing ?? 0) + (style?.fontSize ?? 16) * 0.35);
    final spans = <TextSpan>[];
    text.splitMapJoin(
      _boundary,
      onMatch: (m) {
        spans.add(TextSpan(text: m[0], style: gap));
        return '';
      },
      onNonMatch: (s) {
        if (s.isNotEmpty) spans.add(TextSpan(text: s));
        return '';
      },
    );
    return TextSpan(style: style, children: spans);
  }
}
