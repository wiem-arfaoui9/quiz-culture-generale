import 'package:flutter/material.dart';

/// Palette QuizMaster.
class Palette {
  static const ink = Color(0xFF1C1B3A); // encre : texte principal
  static const indigo = Color(0xFF3D3BC9); // marque
  static const indigoDeep = Color(0xFF23217A); // plateau de jeu
  static const mist = Color(0xFFF3F4F8); // fond clair
  static const mimosa = Color(0xFFFFC93C); // scores, chronomètre
  static const right = Color(0xFF12A150); // bonne réponse
  static const wrong = Color(0xFFE5484D); // mauvaise réponse
}

/// Couleurs dépendant du mode clair / sombre.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.bg,
    required this.surface,
    required this.line,
    required this.ink,
    required this.muted,
    required this.brand,
    required this.brandSoft,
    required this.onBrandSoft,
    required this.accent,
    required this.success,
    required this.successSoft,
    required this.danger,
    required this.dangerSoft,
    required this.stage,
  });

  final Color bg;
  final Color surface;
  final Color line;
  final Color ink;
  final Color muted;
  final Color brand;
  final Color brandSoft;
  final Color onBrandSoft;
  final Color accent;
  final Color success;
  final Color successSoft;
  final Color danger;
  final Color dangerSoft;
  final Color stage; // fond de l'écran de jeu

  static const light = AppColors(
    bg: Palette.mist,
    surface: Colors.white,
    line: Color(0xFFE2E4EE),
    ink: Palette.ink,
    muted: Color(0xFF63657F),
    brand: Palette.indigo,
    brandSoft: Color(0xFFE9E9FB),
    onBrandSoft: Color(0xFF2E2CA8),
    accent: Palette.mimosa,
    success: Palette.right,
    successSoft: Color(0xFFDDF5E6),
    danger: Palette.wrong,
    dangerSoft: Color(0xFFFDE5E6),
    stage: Palette.indigoDeep,
  );

  static const dark = AppColors(
    bg: Color(0xFF121226),
    surface: Color(0xFF1B1B35),
    line: Color(0xFF2D2D4D),
    ink: Color(0xFFEDEDF7),
    muted: Color(0xFFA2A3BD),
    brand: Color(0xFF8D8BFF),
    brandSoft: Color(0xFF2A2960),
    onBrandSoft: Color(0xFFC9C8FF),
    accent: Palette.mimosa,
    success: Color(0xFF3DD68C),
    successSoft: Color(0xFF173B2A),
    danger: Color(0xFFFF6B70),
    dangerSoft: Color(0xFF45202A),
    stage: Color(0xFF17165A),
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(covariant ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return t < 0.5 ? this : other;
  }
}

extension AppThemeX on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
  TextTheme get text => Theme.of(this).textTheme;
}

/// Chiffres à chasse fixe : le score et le chronomètre ne « sautent » pas.
const tabular = [FontFeature.tabularFigures()];

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final c = dark ? AppColors.dark : AppColors.light;

  final scheme = ColorScheme.fromSeed(
    seedColor: Palette.indigo,
    brightness: brightness,
    primary: c.brand,
    onPrimary: dark ? Palette.ink : Colors.white,
    surface: c.surface,
    onSurface: c.ink,
    error: c.danger,
  );

  final base = ThemeData(useMaterial3: true, brightness: brightness, colorScheme: scheme);
  final text = base.textTheme.apply(bodyColor: c.ink, displayColor: c.ink).copyWith(
        displaySmall: base.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -1, color: c.ink),
        headlineMedium: base.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.6, color: c.ink),
        headlineSmall: base.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.4, color: c.ink),
        titleLarge: base.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.2, color: c.ink),
        titleMedium: base.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600, color: c.ink),
        bodyMedium: base.textTheme.bodyMedium?.copyWith(height: 1.45, color: c.ink),
        bodySmall: base.textTheme.bodySmall?.copyWith(color: c.muted),
        labelLarge: base.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
      );

  final radius12 = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  OutlineInputBorder field(Color color, [double w = 1]) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: color, width: w));

  return base.copyWith(
    scaffoldBackgroundColor: c.bg,
    textTheme: text,
    extensions: [c],
    appBarTheme: AppBarTheme(
      backgroundColor: c.bg,
      foregroundColor: c.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge,
    ),
    dividerTheme: DividerThemeData(color: c.line, space: 1, thickness: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface,
      border: field(c.line),
      enabledBorder: field(c.line),
      focusedBorder: field(c.brand, 2),
      errorBorder: field(c.danger),
      focusedErrorBorder: field(c.danger, 2),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: radius12,
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.ink,
        minimumSize: const Size(64, 52),
        side: BorderSide(color: c.line, width: 1.5),
        shape: radius12,
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: c.brand, textStyle: const TextStyle(fontWeight: FontWeight.w600)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.surface,
      indicatorColor: c.brandSoft,
      elevation: 0,
      height: 68,
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: c.surface,
      indicatorColor: c.brandSoft,
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: c.brand),
  );
}
