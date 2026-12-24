import 'package:material_ui/material_ui.dart';

/// Warna resmi Park-On, sama dengan landing page (repo PARK-ON-LANDING-PAGE) dan web admin.
abstract final class ParkOnColors {
  static const brand = Color(0xFF124FA2);
  static const brandDark = Color(0xFF0B3A7A);
  static const brandLight = Color(0xFFBFD0EA);

  /// Oranye. Teks di atasnya memakai [ink], bukan putih.
  static const accent = Color(0xFFF9A61C);
  static const accentSoft = Color(0xFFFEF3DF);
  static const ink = Color(0xFF0F1B2D);
  static const surface = Color(0xFFF4F6FA);

  /// Garis tepi kartu dan kolom isian.
  static const outline = Color(0xFFDDE3EC);

  /// Warna status (bukan warna brand): hijau untuk berhasil, supaya beda jelas dengan info biru.
  static const success = Color(0xFF1B7A43);
  static const successSoft = Color(0xFFE2F4E8);
}

/// Warna status yang ikut terang/gelap. Pakai `context.tones`, bukan konstanta [ParkOnColors],
/// untuk latar lembut dan garis supaya terbaca di kedua tema.
@immutable
class ParkOnTones extends ThemeExtension<ParkOnTones> {
  const ParkOnTones({
    required this.success,
    required this.successSoft,
    required this.onSuccessSoft,
    required this.accentSoft,
    required this.outline,
    required this.page,
  });

  static const light = ParkOnTones(
    success: ParkOnColors.success,
    successSoft: ParkOnColors.successSoft,
    onSuccessSoft: ParkOnColors.success,
    accentSoft: ParkOnColors.accentSoft,
    outline: ParkOnColors.outline,
    page: ParkOnColors.surface,
  );

  /// Gelap netral (bukan navy): biru brand tetap jadi bidang warna di app bar dan tombol utama.
  static const dark = ParkOnTones(
    success: Color(0xFF5FD38D),
    successSoft: Color(0xFF15281D),
    onSuccessSoft: Color(0xFF9BE6B8),
    accentSoft: Color(0xFF2E2414),
    outline: Color(0xFF2A2B2F),
    page: Color(0xFF0F1012),
  );

  final Color success;
  final Color successSoft;
  final Color onSuccessSoft;
  final Color accentSoft;
  final Color outline;

  /// Latar halaman di belakang kartu.
  final Color page;

  @override
  ParkOnTones copyWith({
    Color? success,
    Color? successSoft,
    Color? onSuccessSoft,
    Color? accentSoft,
    Color? outline,
    Color? page,
  }) =>
      ParkOnTones(
        success: success ?? this.success,
        successSoft: successSoft ?? this.successSoft,
        onSuccessSoft: onSuccessSoft ?? this.onSuccessSoft,
        accentSoft: accentSoft ?? this.accentSoft,
        outline: outline ?? this.outline,
        page: page ?? this.page,
      );

  @override
  ParkOnTones lerp(ParkOnTones? other, double t) {
    if (other == null) return this;
    return ParkOnTones(
      success: Color.lerp(success, other.success, t)!,
      successSoft: Color.lerp(successSoft, other.successSoft, t)!,
      onSuccessSoft: Color.lerp(onSuccessSoft, other.onSuccessSoft, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      outline: Color.lerp(outline, other.outline, t)!,
      page: Color.lerp(page, other.page, t)!,
    );
  }
}

extension ParkOnTonesContext on BuildContext {
  ParkOnTones get tones => Theme.of(this).extension<ParkOnTones>() ?? ParkOnTones.light;
}

const _headingFont = 'PlusJakartaSans';

/// Tema Park-On. Mode gelap tetap memakai app bar biru brand dan tombol oranye; biru untuk teks dan
/// tombol dibuat lebih terang supaya terbaca di latar gelap.
ThemeData buildParkOnTheme({Brightness brightness = Brightness.light}) {
  final dark = brightness == Brightness.dark;
  final tones = dark ? ParkOnTones.dark : ParkOnTones.light;
  final scheme = dark
      ? ColorScheme.fromSeed(
          seedColor: ParkOnColors.brand,
          brightness: Brightness.dark,
          primary: const Color(0xFF8FB6F0),
          onPrimary: ParkOnColors.brandDark,
          primaryContainer: const Color(0xFF1B2D4A),
          onPrimaryContainer: const Color(0xFFD6E4FA),
          secondaryContainer: const Color(0xFF1B2D4A),
          onSecondaryContainer: const Color(0xFFD6E4FA),
          tertiary: ParkOnColors.accent,
          onTertiary: ParkOnColors.ink,
          tertiaryContainer: const Color(0xFF332611),
          onTertiaryContainer: const Color(0xFFFFCF7A),
          errorContainer: const Color(0xFF3A1717),
          onErrorContainer: const Color(0xFFFFB4AB),
          surface: const Color(0xFF18191C),
          onSurface: const Color(0xFFECEDEF),
          onSurfaceVariant: const Color(0xFFA3A6AD),
          surfaceContainerHighest: const Color(0xFF26282C),
        )
      : ColorScheme.fromSeed(
          seedColor: ParkOnColors.brand,
          primary: ParkOnColors.brand,
          onPrimary: Colors.white,
          primaryContainer: const Color(0xFFDCE6F5),
          onPrimaryContainer: ParkOnColors.brandDark,
          secondaryContainer: const Color(0xFFDCE6F5),
          onSecondaryContainer: ParkOnColors.brandDark,
          tertiary: ParkOnColors.accent,
          onTertiary: ParkOnColors.ink,
          tertiaryContainer: ParkOnColors.accentSoft,
          onTertiaryContainer: const Color(0xFF5C3B00),
          surface: Colors.white,
          onSurface: ParkOnColors.ink,
        );
  final base = ThemeData(colorScheme: scheme, useMaterial3: true, fontFamily: 'Inter');
  TextStyle? heading(TextStyle? s) => s?.copyWith(fontFamily: _headingFont, fontWeight: FontWeight.w700);
  return base.copyWith(
    extensions: [tones],
    scaffoldBackgroundColor: tones.page,
    textTheme: base.textTheme.copyWith(
      headlineMedium: heading(base.textTheme.headlineMedium),
      headlineSmall: heading(base.textTheme.headlineSmall),
      titleLarge: heading(base.textTheme.titleLarge),
      titleMedium: heading(base.textTheme.titleMedium)?.copyWith(fontSize: 18),
      // Isi minimal 16 px, catatan minimal 14 px (aturan UI untuk semua kalangan).
      bodyMedium: base.textTheme.bodyMedium?.copyWith(fontSize: 16, height: 1.4),
      bodySmall: base.textTheme.bodySmall?.copyWith(fontSize: 14, height: 1.4),
      labelMedium: base.textTheme.labelMedium?.copyWith(fontSize: 14),
    ),
    cardTheme: CardThemeData(
      color: scheme.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        // Tema gelap: kartu dibedakan dari latar oleh warnanya saja, tanpa garis.
        side: dark ? BorderSide.none : BorderSide(color: tones.outline),
      ),
      clipBehavior: Clip.antiAlias,
    ),
    dividerTheme: DividerThemeData(color: tones.outline, space: 1),
    appBarTheme: AppBarTheme(
      backgroundColor: dark ? ParkOnColors.brandDark : ParkOnColors.brand,
      surfaceTintColor: Colors.transparent,
      foregroundColor: Colors.white,
      titleTextStyle: const TextStyle(
        fontFamily: _headingFont,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: Colors.white,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: dark ? const Color(0xFF141517) : Colors.white,
      indicatorColor: dark ? ParkOnColors.brand : null,
      iconTheme: dark
          ? WidgetStateProperty.resolveWith(
              (s) => IconThemeData(color: s.contains(WidgetState.selected) ? Colors.white : scheme.onSurfaceVariant),
            )
          : null,
    ),
    // Pengguna membuka app di luar ruangan, termasuk orang tua: tombol dan teks dibuat besar.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        // Tombol utama tetap biru brand di tema gelap; teks biru terang hanya untuk tautan.
        backgroundColor: dark ? ParkOnColors.brand : null,
        foregroundColor: dark ? Colors.white : null,
        minimumSize: const Size(88, 56),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 18, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(88, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        side: BorderSide(color: dark ? tones.outline : ParkOnColors.brandLight),
        textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? const Color(0xFFE6EBF2) : ParkOnColors.ink,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      contentTextStyle: TextStyle(fontFamily: 'Inter', fontSize: 16, color: dark ? ParkOnColors.ink : Colors.white),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: dark ? BorderSide.none : BorderSide(color: tones.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.primary, width: 2),
      ),
      filled: true,
      fillColor: dark ? scheme.surfaceContainerHighest : scheme.surface,
    ),
  );
}

/// Logo resmi Park-On. [onDark]: versi putih untuk latar biru.
class ParkOnLogo extends StatelessWidget {
  const ParkOnLogo({super.key, this.height = 22, this.onDark = false});

  final double height;
  final bool onDark;

  @override
  Widget build(BuildContext context) => Image.asset(
        onDark ? 'assets/brand/logo_putih.png' : 'assets/brand/logo_warna.png',
        height: height,
        semanticLabel: 'Park-On',
      );
}
