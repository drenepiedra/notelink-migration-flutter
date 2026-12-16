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

const lightColors = AppColors(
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

const darkColors = AppColors(
  bg: Color(0xFF0F1113),
  proBg: Color(0xFF0F1113),
  surface: Color(0xFF1A1D21),
  keyBar: Color(0xFF1E2226),
  text: Color(0xFFEDEFF1),
  textSecondary: Color(0xFF9AA3AD),
  textBody: Color(0xFFC4CAD2),
  divider: Color(0xFF262B31),
  border: Color(0xFF343B43),
  accent: Color(0xFF8A76FF),
  accentSoft: Color(0xFF241A4A),
  accentSoftText: Color(0xFFB9ACFF),
  income: Color(0xFF4ADE80),
  totalDot: Color(0xFFA78BFA),
  totalTint: Color(0xFF2A2140),
  chipText: Color(0xFFC4B5FD),
  thumbLetter: Color(0xFF1F2328),
  activeRow: Color(0xFF1C2831),
  danger: Color(0xFFFF6B5E),
  white: Color(0xFFFFFFFF),
  card: Color(0xFF1A1D21),
  scrim: Color(0x80000000),
  priceSheetScrim: Color(0x8C000000),
  menuDivider: Color(0xFF262B31),
);

class Palette {
  final String id;
  final String labelKey;
  final bool dark;
  final Color bg;
  final Color card;
  final Color keyBar;
  final Color chip;
  final Color text;
  final Color muted;
  final Color divider;
  final Color border;
  final Color number;
  final Color income;
  final Color danger;
  const Palette({
    required this.id,
    required this.labelKey,
    required this.dark,
    required this.bg,
    required this.card,
    required this.keyBar,
    required this.chip,
    required this.text,
    required this.muted,
    required this.divider,
    required this.border,
    required this.number,
    required this.income,
    required this.danger,
  });
}

const List<Palette> palettes = [
  Palette(
    id: 'light',
    labelKey: 'settings.themeLight',
    dark: false,
    bg: Color(0xFFF6F8FA),
    card: Color(0xFFFFFFFF),
    keyBar: Color(0xFFF6F8FA),
    chip: Color(0xFFF6F8FA),
    text: Color(0xFF1F2328),
    muted: Color(0xFF656D76),
    divider: Color(0xFFD0D7DE),
    border: Color(0xFFD0D7DE),
    number: Color(0xFF0969DA),
    income: Color(0xFF1A7F37),
    danger: Color(0xFFCF222E),
  ),
  Palette(
    id: 'dark',
    labelKey: 'settings.themeDark',
    dark: true,
    bg: Color(0xFF0D1117),
    card: Color(0xFF161B22),
    keyBar: Color(0xFF0D1117),
    chip: Color(0xFF21262D),
    text: Color(0xFFE6EDF3),
    muted: Color(0xFF8B949E),
    divider: Color(0xFF30363D),
    border: Color(0xFF30363D),
    number: Color(0xFF58A6FF),
    income: Color(0xFF3FB950),
    danger: Color(0xFFF85149),
  ),
  Palette(
    id: 'dimmed',
    labelKey: 'settings.themeDimmed',
    dark: true,
    bg: Color(0xFF22272E),
    card: Color(0xFF2D333B),
    keyBar: Color(0xFF22272E),
    chip: Color(0xFF373E47),
    text: Color(0xFFADBAC7),
    muted: Color(0xFF768390),
    divider: Color(0xFF444C56),
    border: Color(0xFF444C56),
    number: Color(0xFF539BF5),
    income: Color(0xFF57AB5A),
    danger: Color(0xFFE5534B),
  ),
  Palette(
    id: 'contrast',
    labelKey: 'settings.themeContrast',
    dark: true,
    bg: Color(0xFF010409),
    card: Color(0xFF0D1117),
    keyBar: Color(0xFF010409),
    chip: Color(0xFF21262D),
    text: Color(0xFFF0F6FC),
    muted: Color(0xFF9198A1),
    divider: Color(0xFF3D444D),
    border: Color(0xFF57606A),
    number: Color(0xFF71B7FF),
    income: Color(0xFF26CD4D),
    danger: Color(0xFFFF7B72),
  ),
  Palette(
    id: 'sepia',
    labelKey: 'settings.themeSepia',
    dark: false,
    bg: Color(0xFFF2E9D8),
    card: Color(0xFFFBF4E4),
    keyBar: Color(0xFFEDE1C9),
    chip: Color(0xFFF5EAD4),
    text: Color(0xFF3B3226),
    muted: Color(0xFF7A6A55),
    divider: Color(0xFFE0D3B8),
    border: Color(0xFFD6C7A8),
    number: Color(0xFF9A5B13),
    income: Color(0xFF4C7A34),
    danger: Color(0xFFB23A2E),
  ),
  Palette(
    id: 'ocean',
    labelKey: 'settings.themeOcean',
    dark: true,
    bg: Color(0xFF0B1F2A),
    card: Color(0xFF102A38),
    keyBar: Color(0xFF0B1F2A),
    chip: Color(0xFF16394A),
    text: Color(0xFFD7EAF3),
    muted: Color(0xFF7FA3B5),
    divider: Color(0xFF1E4356),
    border: Color(0xFF265469),
    number: Color(0xFF4CC9F0),
    income: Color(0xFF56D364),
    danger: Color(0xFFFF7B72),
  ),
];

const List<String> paletteIds = ['auto', 'light', 'dark', 'dimmed', 'contrast', 'sepia', 'ocean'];

Palette? getPalette(String id) {
  if (id == 'auto') return null;
  for (final p in palettes) {
    if (p.id == id) return p;
  }
  return null;
}

/// Builds a complete, self-consistent palette. Keeping every token derived
/// from the palette (instead of mixing it with the light/dark base) is what
/// makes switching themes reliable: no leftover colors from the previous mode.
AppColors paletteColors(Palette p) => AppColors(
      bg: p.bg,
      proBg: p.bg,
      surface: p.chip,
      keyBar: p.keyBar,
      text: p.text,
      textSecondary: p.muted,
      textBody: p.text,
      divider: p.divider,
      border: p.border,
      accent: p.number,
      accentSoft: p.chip,
      accentSoftText: p.number,
      income: p.income,
      totalDot: p.number,
      totalTint: p.chip,
      chipText: p.number,
      thumbLetter: const Color(0xFF1F2328),
      activeRow: p.chip,
      danger: p.danger,
      white: const Color(0xFFFFFFFF),
      card: p.card,
      scrim: p.dark ? const Color(0x99000000) : const Color(0x331F2328),
      priceSheetScrim: p.dark ? const Color(0x8C000000) : const Color(0x331F2328),
      menuDivider: p.divider,
    );

/// Colors used by a theme swatch preview (works for "auto" too).
AppColors previewColors(String paletteId, {required bool darkMode}) {
  final palette = getPalette(paletteId);
  if (palette == null) return darkMode ? darkColors : lightColors;
  return paletteColors(palette);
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
