import 'package:flutter/material.dart';

/// Palette QuizMaster : bleu nuit, violet, blanc, touches dorées.
class Palette {
  static const night = Color(0xFF0A0B26); // fond principal
  static const nightDeep = Color(0xFF06071A); // fond le plus sombre
  static const card = Color(0xFF15173F); // cartes
  static const cardHigh = Color(0xFF1D2054); // cartes au premier plan, champs
  static const line = Color(0xFF2B2F6B); // bordures discrètes
  static const ink = Color(0xFFFFFFFF); // texte principal
  static const muted = Color(0xFFA4A7D8); // texte secondaire
  static const indigo = Color(0xFF4F46E5);
  static const violet = Color(0xFF7C4DFF);
  static const violetSoft = Color(0xFF2C2770);
  static const gold = Color(0xFFFFC93C);
  static const goldDeep = Color(0xFFF5A524);
  static const right = Color(0xFF22C55E);
  static const wrong = Color(0xFFF43F5E);

  // Compatibilité avec les écrans existants
  static const mimosa = gold;
  static const indigoDeep = night;

  /// Dégradé des boutons principaux (indigo → violet).
  static const brandGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [Color(0xFF5B4BF5), Color(0xFF8B5CF6)],
  );

  static const goldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFD866), Color(0xFFF5A524)],
  );

  /// Couleurs des tuiles de catégories, attribuées par identifiant.
  static const tileGradients = [
    [Color(0xFF4F7CFF), Color(0xFF6D4BFF)], // bleu
    [Color(0xFFFF8A3D), Color(0xFFE5484D)], // orange
    [Color(0xFF8B5CF6), Color(0xFFC026D3)], // violet
    [Color(0xFF14B8A6), Color(0xFF0EA5E9)], // turquoise
    [Color(0xFFF5A524), Color(0xFFEF6C00)], // or
    [Color(0xFF22C55E), Color(0xFF0D9488)], // vert
  ];

  static LinearGradient tileGradient(int seed) {
    final c = tileGradients[seed.abs() % tileGradients.length];
    return LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: c);
  }
}

/// Couleurs sémantiques (l'application est en mode sombre).
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.bg,
    required this.surface,
    required this.surfaceHigh,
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
  final Color surfaceHigh;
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
  final Color stage;

  static const dark = AppColors(
    bg: Palette.night,
    surface: Palette.card,
    surfaceHigh: Palette.cardHigh,
    line: Palette.line,
    ink: Palette.ink,
    muted: Palette.muted,
    brand: Color(0xFF8B7BFF),
    brandSoft: Palette.violetSoft,
    onBrandSoft: Color(0xFFD6D0FF),
    accent: Palette.gold,
    success: Palette.right,
    successSoft: Color(0xFF123A2B),
    danger: Palette.wrong,
    dangerSoft: Color(0xFF431A2C),
    stage: Palette.nightDeep,
  );

  // Le thème clair reprend la même identité sombre (l'application est conçue en dark mode).
  static const light = dark;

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

/// [brightness] est accepté pour compatibilité : l'identité visuelle est toujours sombre.
ThemeData buildTheme([Brightness brightness = Brightness.dark]) {
  const c = AppColors.dark;

  final scheme = ColorScheme.fromSeed(
    seedColor: Palette.violet,
    brightness: Brightness.dark,
    primary: Palette.violet,
    onPrimary: Colors.white,
    secondary: Palette.gold,
    onSecondary: Palette.night,
    secondaryContainer: Palette.violetSoft,
    onSecondaryContainer: Colors.white,
    surface: Palette.card,
    onSurface: Palette.ink,
    onSurfaceVariant: Palette.muted,
    surfaceContainerLowest: Palette.nightDeep,
    surfaceContainerLow: Palette.night,
    surfaceContainer: Palette.card,
    surfaceContainerHigh: Palette.cardHigh,
    surfaceContainerHighest: Palette.cardHigh,
    outline: Palette.line,
    outlineVariant: Palette.line,
    error: Palette.wrong,
  );

  final base = ThemeData(useMaterial3: true, brightness: Brightness.dark, colorScheme: scheme);
  final t = base.textTheme.apply(bodyColor: c.ink, displayColor: c.ink);
  final text = t.copyWith(
    displaySmall: t.displaySmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -1),
    headlineMedium: t.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.6, fontSize: 28),
    headlineSmall: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.4),
    titleLarge: t.titleLarge?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.2, fontSize: 20),
    titleMedium: t.titleMedium?.copyWith(fontWeight: FontWeight.w700),
    bodyLarge: t.bodyLarge?.copyWith(height: 1.45),
    bodyMedium: t.bodyMedium?.copyWith(height: 1.45),
    bodySmall: t.bodySmall?.copyWith(color: c.muted),
    labelLarge: t.labelLarge?.copyWith(fontWeight: FontWeight.w700),
  );

  final radius = RoundedRectangleBorder(borderRadius: BorderRadius.circular(18));
  OutlineInputBorder field(Color color, [double w = 1]) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: color, width: w));

  return base.copyWith(
    scaffoldBackgroundColor: c.bg,
    canvasColor: c.bg,
    textTheme: text,
    extensions: const [c],
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: c.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge,
    ),
    dividerTheme: DividerThemeData(color: c.line.withAlpha(150), space: 1, thickness: 1),
    iconTheme: const IconThemeData(color: Palette.ink),
    listTileTheme: ListTileThemeData(iconColor: c.muted, textColor: c.ink),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface,
      hintStyle: TextStyle(color: c.muted),
      labelStyle: TextStyle(color: c.muted),
      floatingLabelStyle: const TextStyle(color: Palette.gold),
      helperStyle: TextStyle(color: c.muted),
      prefixIconColor: c.muted,
      suffixIconColor: c.muted,
      border: field(c.line),
      enabledBorder: field(c.line),
      focusedBorder: field(Palette.violet, 2),
      errorBorder: field(c.danger),
      focusedErrorBorder: field(c.danger, 2),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Palette.violet,
        foregroundColor: Colors.white,
        disabledBackgroundColor: c.surfaceHigh,
        disabledForegroundColor: c.muted,
        minimumSize: const Size(64, 56),
        shape: radius,
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.ink,
        minimumSize: const Size(64, 56),
        side: BorderSide(color: c.line, width: 1.5),
        shape: radius,
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: Palette.gold, textStyle: const TextStyle(fontWeight: FontWeight.w700)),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: Palette.violet,
      foregroundColor: Colors.white,
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: c.stage,
      indicatorColor: Palette.violetSoft,
      selectedIconTheme: const IconThemeData(color: Palette.gold),
      unselectedIconTheme: IconThemeData(color: c.muted),
      selectedLabelTextStyle: const TextStyle(color: Palette.ink, fontWeight: FontWeight.w700),
      unselectedLabelTextStyle: TextStyle(color: c.muted),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Palette.cardHigh,
      contentTextStyle: TextStyle(color: Palette.ink),
      actionTextColor: Palette.gold,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: Palette.gold),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: c.surfaceHigh, borderRadius: BorderRadius.circular(10)),
      textStyle: const TextStyle(color: Palette.ink),
    ),
  );
}
