import 'package:flutter/material.dart';

class AppColors {
  final Color bg;
  final Color proBg;
  final Color surface;
  final Color keyBar;
  final Color text;
  final Color textSecondary;
  final Color textBody;
  final Color divider;
  final Color border;
  final Color accent;
  final Color accentSoft;
  final Color accentSoftText;
  final Color income;
  final Color totalDot;
  final Color totalTint;
  final Color chipText;
  final Color thumbLetter;
  final Color activeRow;
  final Color danger;
  final Color white;
  final Color card;
  final Color scrim;
  final Color priceSheetScrim;
  final Color menuDivider;

  const AppColors({
    required this.bg,
    required this.proBg,
    required this.surface,
    required this.keyBar,
    required this.text,
    required this.textSecondary,
    required this.textBody,
    required this.divider,
    required this.border,
    required this.accent,
    required this.accentSoft,
    required this.accentSoftText,
    required this.income,
    required this.totalDot,
    required this.totalTint,
    required this.chipText,
    required this.thumbLetter,
    required this.activeRow,
    required this.danger,
    required this.white,
    required this.card,
    required this.scrim,
    required this.priceSheetScrim,
    required this.menuDivider,
  });

  AppColors copyWith({
    Color? bg,
    Color? proBg,
    Color? surface,
    Color? keyBar,
    Color? text,
    Color? textSecondary,
    Color? textBody,
    Color? divider,
    Color? border,
    Color? accent,
    Color? accentSoft,
    Color? accentSoftText,
    Color? income,
    Color? totalDot,
    Color? totalTint,
    Color? chipText,
    Color? activeRow,
    Color? danger,
    Color? card,
  }) =>
      AppColors(
        bg: bg ?? this.bg,
        proBg: proBg ?? this.proBg,
        surface: surface ?? this.surface,
        keyBar: keyBar ?? this.keyBar,
        text: text ?? this.text,
        textSecondary: textSecondary ?? this.textSecondary,
        textBody: textBody ?? this.textBody,
        divider: divider ?? this.divider,
        border: border ?? this.border,
        accent: accent ?? this.accent,
        accentSoft: accentSoft ?? this.accentSoft,
        accentSoftText: accentSoftText ?? this.accentSoftText,
        income: income ?? this.income,
        totalDot: totalDot ?? this.totalDot,
        totalTint: totalTint ?? this.totalTint,
        chipText: chipText ?? this.chipText,
        thumbLetter: thumbLetter,
        activeRow: activeRow ?? this.activeRow,
        danger: danger ?? this.danger,
        white: white,
        card: card ?? this.card,
        scrim: scrim,
        priceSheetScrim: priceSheetScrim,
        menuDivider: menuDivider,
      );

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppColors &&
        other.bg == bg &&
        other.proBg == proBg &&
        other.surface == surface &&
        other.keyBar == keyBar &&
        other.text == text &&
        other.textSecondary == textSecondary &&
        other.textBody == textBody &&
        other.divider == divider &&
        other.border == border &&
        other.accent == accent &&
        other.accentSoft == accentSoft &&
        other.accentSoftText == accentSoftText &&
        other.income == income &&
        other.totalDot == totalDot &&
        other.totalTint == totalTint &&
        other.chipText == chipText &&
        other.thumbLetter == thumbLetter &&
        other.activeRow == activeRow &&
        other.danger == danger &&
        other.white == white &&
        other.card == card &&
        other.scrim == scrim &&
        other.priceSheetScrim == priceSheetScrim &&
        other.menuDivider == menuDivider;
  }

  @override
  int get hashCode => Object.hashAll([
        bg,
        proBg,
        surface,
        keyBar,
        text,
        textSecondary,
        textBody,
        divider,
        border,
        accent,
        accentSoft,
        accentSoftText,
        income,
        totalDot,
        totalTint,
        chipText,
        thumbLetter,
        activeRow,
        danger,
        white,
        card,
        scrim,
        priceSheetScrim,
        menuDivider,
      ]);
}

/// "Lila": the default light theme. Cool gray paper, one accent color and
/// everything else quiet, so the numbers stand out.
const lightColors = AppColors(
  bg: Color(0xFFEFF1F5),
  proBg: Color(0xFFE6E9EF),
  surface: Color(0xFFE6E9EF),
  keyBar: Color(0xFFE6E9EF),
  text: Color(0xFF4C4F69),
  textSecondary: Color(0xFF6C6F85),
  textBody: Color(0xFF5C5F77),
  divider: Color(0xFFDCE0E8),
  border: Color(0xFFCCD0DA),
  accent: Color(0xFF8839EF),
  accentSoft: Color(0xFFE8DDFB),
  accentSoftText: Color(0xFF6A1FCC),
  income: Color(0xFF2E7D1F),
  totalDot: Color(0xFF8839EF),
  totalTint: Color(0xFFE8DDFB),
  chipText: Color(0xFF8839EF),
  thumbLetter: Color(0xFF1F2328),
  activeRow: Color(0xFFE6E9EF),
  danger: Color(0xFFD20F39),
  white: Color(0xFFFFFFFF),
  card: Color(0xFFF7F8FA),
  scrim: Color(0x471E1E2E),
  priceSheetScrim: Color(0x331E1E2E),
  menuDivider: Color(0xFFDCE0E8),
);

/// "Noche": the default dark theme.
const darkColors = AppColors(
  bg: Color(0xFF1E1E2E),
  proBg: Color(0xFF181825),
  surface: Color(0xFF28283A),
  keyBar: Color(0xFF181825),
  text: Color(0xFFCDD6F4),
  textSecondary: Color(0xFF9399B2),
  textBody: Color(0xFFBAC2DE),
  divider: Color(0xFF2A2B3C),
  border: Color(0xFF45475A),
  accent: Color(0xFFCBA6F7),
  accentSoft: Color(0xFF3A2F55),
  accentSoftText: Color(0xFFCBA6F7),
  income: Color(0xFFA6E3A1),
  totalDot: Color(0xFFCBA6F7),
  totalTint: Color(0xFF3A2F55),
  chipText: Color(0xFFCBA6F7),
  thumbLetter: Color(0xFF1F2328),
  activeRow: Color(0xFF26263A),
  danger: Color(0xFFF38BA8),
  white: Color(0xFFFFFFFF),
  card: Color(0xFF232336),
  scrim: Color(0x99000000),
  priceSheetScrim: Color(0x8C000000),
  menuDivider: Color(0xFF2A2B3C),
);

/// "Ámbar": a warm light theme.
const amberColors = AppColors(
  bg: Color(0xFFF6F3EE),
  proBg: Color(0xFFEEE9E1),
  surface: Color(0xFFEEE9E1),
  keyBar: Color(0xFFEEE9E1),
  text: Color(0xFF4A4238),
  textSecondary: Color(0xFF786E61),
  textBody: Color(0xFF5E5549),
  divider: Color(0xFFE5DED3),
  border: Color(0xFFD6CEC1),
  accent: Color(0xFFB65208),
  accentSoft: Color(0xFFF6E2CF),
  accentSoftText: Color(0xFFA84A05),
  income: Color(0xFF4C7324),
  totalDot: Color(0xFFD2600A),
  totalTint: Color(0xFFF6E2CF),
  chipText: Color(0xFFD2600A),
  thumbLetter: Color(0xFF1F2328),
  activeRow: Color(0xFFEEE9E1),
  danger: Color(0xFFC0392B),
  white: Color(0xFFFFFFFF),
  card: Color(0xFFFBF9F5),
  scrim: Color(0x472A241D),
  priceSheetScrim: Color(0x332A241D),
  menuDivider: Color(0xFFE5DED3),
);

/// "Clásico": the original NoteLink look (warm white with the brand violet).
const classicColors = AppColors(
  bg: Color(0xFFFBFBF9),
  proBg: Color(0xFFF1F3EF),
  surface: Color(0xFFF1F3EF),
  keyBar: Color(0xFFEDEFEA),
  text: Color(0xFF1F2328),
  textSecondary: Color(0xFF6B7280),
  textBody: Color(0xFF3F454F),
  divider: Color(0xFFE8E6E0),
  border: Color(0xFFD9D6CE),
  accent: Color(0xFF460CFF),
  accentSoft: Color(0xFFE4DFFF),
  accentSoftText: Color(0xFF2A1A7A),
  income: Color(0xFF15803D),
  totalDot: Color(0xFF7C3AED),
  totalTint: Color(0xFFF3EEFB),
  chipText: Color(0xFF5B21B6),
  thumbLetter: Color(0xFF1F2328),
  activeRow: Color(0xFFF1F5F2),
  danger: Color(0xFFC62828),
  white: Color(0xFFFFFFFF),
  card: Color(0xFFFFFFFF),
  scrim: Color(0x471F2328),
  priceSheetScrim: Color(0x331F2328),
  menuDivider: Color(0xFFEDEBE6),
);

class Palette {
  final String id;
  final String labelKey;
  final bool dark;
  final AppColors colors;
  const Palette(this.id, this.labelKey, this.dark, this.colors);
}

/// The themes of the app, the same ones in the menu and in the onboarding.
const List<Palette> palettes = [
  Palette('lila', 'settings.themeLila', false, lightColors),
  Palette('noche', 'settings.themeNoche', true, darkColors),
  Palette('ambar', 'settings.themeAmbar', false, amberColors),
  Palette('classic', 'settings.themeClassic', false, classicColors),
];

final List<String> paletteIds = ['auto', ...palettes.map((p) => p.id)];

/// Themes offered until 1.3, sent to the closest one that is still there.
const Map<String, String> _retiredThemes = {
  'light': 'lila',
  'dark': 'noche',
  'dimmed': 'noche',
  'contrast': 'noche',
  'ocean': 'noche',
  'sepia': 'ambar',
};

/// A theme id that exists, from one that may come from an older version.
String currentThemeId(String id) {
  final value = _retiredThemes[id] ?? id;
  return paletteIds.contains(value) ? value : 'auto';
}

bool isDarkPalette(String id) => getPalette(id)?.dark ?? false;

Palette? getPalette(String id) {
  for (final p in palettes) {
    if (p.id == id) return p;
  }
  return null;
}

/// Background of the green badge behind an income amount.
Color incomeBadge(AppColors colors, bool dark) => colors.income.withValues(alpha: dark ? 0.2 : 0.16);

/// Income amount on its badge: a darker green in light themes, to read well
/// over the pale one.
Color incomeBadgeText(AppColors colors, bool dark) =>
    dark ? colors.income : Color.lerp(colors.income, const Color(0xFF000000), 0.25)!;

/// Readable text color on top of the accent (dark themes use a pale accent).
Color onAccent(AppColors colors) =>
    ThemeData.estimateBrightnessForColor(colors.accent) == Brightness.dark ? colors.white : const Color(0xFF1E1E2E);

/// Colors used by a theme swatch preview (works for "auto" too).
AppColors previewColors(String paletteId, {required bool darkMode}) {
  final palette = getPalette(paletteId);
  if (palette == null) return darkMode ? darkColors : lightColors;
  return palette.colors;
}

class AppTheme extends InheritedWidget {
  final AppColors colors;
  final bool dark;
  final bool modern;
  final double fontScale;

  const AppTheme({
    super.key,
    required this.colors,
    required this.dark,
    required this.modern,
    required this.fontScale,
    required super.child,
  });

  static AppTheme of(BuildContext context) {
    final theme = context.dependOnInheritedWidgetOfExactType<AppTheme>();
    assert(theme != null, 'AppTheme missing');
    return theme!;
  }

  @override
  bool updateShouldNotify(AppTheme oldWidget) =>
      colors != oldWidget.colors ||
      dark != oldWidget.dark ||
      modern != oldWidget.modern ||
      fontScale != oldWidget.fontScale;
}

ThemeData buildMaterialTheme(AppColors colors, bool dark) {
  final scheme = ColorScheme.fromSeed(
    seedColor: colors.accent,
    brightness: dark ? Brightness.dark : Brightness.light,
    surface: colors.bg,
    onSurface: colors.text,
    primary: colors.accent,
    onPrimary: colors.white,
    error: colors.danger,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: dark ? Brightness.dark : Brightness.light,
    colorScheme: scheme,
    scaffoldBackgroundColor: colors.bg,
    fontFamily: 'Manrope',
    splashFactory: InkSparkle.splashFactory,
    textTheme: const TextTheme().apply(
      bodyColor: colors.text,
      displayColor: colors.text,
      fontFamily: 'Manrope',
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: colors.bg,
      foregroundColor: colors.text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    dividerColor: colors.divider,
    inputDecorationTheme: InputDecorationTheme(
      filled: false,
      hintStyle: TextStyle(color: colors.textSecondary.withValues(alpha: 0.6), fontFamily: 'Manrope'),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colors.card,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: colors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
    ),
    dialogTheme: DialogThemeData(backgroundColor: colors.card, surfaceTintColor: Colors.transparent),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: colors.accent,
      selectionColor: colors.accent.withValues(alpha: 0.22),
      selectionHandleColor: colors.accent,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: colors.text,
      contentTextStyle: TextStyle(color: colors.bg, fontFamily: 'Manrope', fontSize: 14),
      behavior: SnackBarBehavior.floating,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStatePropertyAll(colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? colors.accent : colors.border,
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
  );
}
