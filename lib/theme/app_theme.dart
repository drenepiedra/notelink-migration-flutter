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
    Color? thumbLetter,
    Color? activeRow,
    Color? danger,
    Color? white,
    Color? card,
    Color? scrim,
    Color? priceSheetScrim,
    Color? menuDivider,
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
        thumbLetter: thumbLetter ?? this.thumbLetter,
        activeRow: activeRow ?? this.activeRow,
        danger: danger ?? this.danger,
        white: white ?? this.white,
        card: card ?? this.card,
        scrim: scrim ?? this.scrim,
        priceSheetScrim: priceSheetScrim ?? this.priceSheetScrim,
        menuDivider: menuDivider ?? this.menuDivider,
      );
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
  final Color proBg;
  final Color surface;
  final Color card;
  final Color keyBar;
  final Color chip;
  final Color chipText;
  final Color text;
  final Color muted;
  final Color divider;
  final Color border;
  final Color number;
  final Color income;
  final Color danger;
  final Color totalDot;
  final Color totalTint;
  final Color activeRow;
  const Palette({
    required this.id,
    required this.labelKey,
    required this.dark,
    required this.bg,
    required this.proBg,
    required this.surface,
    required this.card,
    required this.keyBar,
    required this.chip,
    required this.chipText,
    required this.text,
    required this.muted,
    required this.divider,
    required this.border,
    required this.number,
    required this.income,
    required this.danger,
    required this.totalDot,
    required this.totalTint,
    required this.activeRow,
  });
}

const List<Palette> palettes = [
  Palette(
    id: 'light',
    labelKey: 'settings.themeLight',
    dark: false,
    bg: Color(0xFFF6F8FA),
    proBg: Color(0xFFEDF1F5),
    surface: Color(0xFFEDF1F5),
    card: Color(0xFFFFFFFF),
    keyBar: Color(0xFFF6F8FA),
    chip: Color(0xFFDDF4FF),
    chipText: Color(0xFF0550AE),
    text: Color(0xFF1F2328),
    muted: Color(0xFF656D76),
    divider: Color(0xFFD0D7DE),
    border: Color(0xFFD0D7DE),
    number: Color(0xFF0969DA),
    income: Color(0xFF1A7F37),
    danger: Color(0xFFCF222E),
    totalDot: Color(0xFF0969DA),
    totalTint: Color(0xFFDDF4FF),
    activeRow: Color(0xFFEEF6FF),
  ),
  Palette(
    id: 'dark',
    labelKey: 'settings.themeDark',
    dark: true,
    bg: Color(0xFF0D1117),
    proBg: Color(0xFF090C10),
    surface: Color(0xFF161B22),
    card: Color(0xFF161B22),
    keyBar: Color(0xFF0D1117),
    chip: Color(0xFF1F6FEB),
    chipText: Color(0xFFE6EDF3),
    text: Color(0xFFE6EDF3),
    muted: Color(0xFF8B949E),
    divider: Color(0xFF30363D),
    border: Color(0xFF30363D),
    number: Color(0xFF58A6FF),
    income: Color(0xFF3FB950),
    danger: Color(0xFFF85149),
    totalDot: Color(0xFF58A6FF),
    totalTint: Color(0xFF172A44),
    activeRow: Color(0xFF161F2B),
  ),
  Palette(
    id: 'dimmed',
    labelKey: 'settings.themeDimmed',
    dark: true,
    bg: Color(0xFF22272E),
    proBg: Color(0xFF1C2128),
    surface: Color(0xFF2D333B),
    card: Color(0xFF2D333B),
    keyBar: Color(0xFF22272E),
    chip: Color(0xFF1F4B78),
    chipText: Color(0xFFADBAC7),
    text: Color(0xFFADBAC7),
    muted: Color(0xFF768390),
    divider: Color(0xFF444C56),
    border: Color(0xFF444C56),
    number: Color(0xFF539BF5),
    income: Color(0xFF57AB5A),
    danger: Color(0xFFE5534B),
    totalDot: Color(0xFF539BF5),
    totalTint: Color(0xFF1E344A),
    activeRow: Color(0xFF2A313A),
  ),
  Palette(
    id: 'contrast',
    labelKey: 'settings.themeContrast',
    dark: true,
    bg: Color(0xFF010409),
    proBg: Color(0xFF000000),
    surface: Color(0xFF0D1117),
    card: Color(0xFF0D1117),
    keyBar: Color(0xFF010409),
    chip: Color(0xFF1B4E8F),
    chipText: Color(0xFFF0F6FC),
    text: Color(0xFFF0F6FC),
    muted: Color(0xFF9198A1),
    divider: Color(0xFF3D444D),
    border: Color(0xFF57606A),
    number: Color(0xFF71B7FF),
    income: Color(0xFF26CD4D),
    danger: Color(0xFFFF7B72),
    totalDot: Color(0xFF71B7FF),
    totalTint: Color(0xFF0B2A4A),
    activeRow: Color(0xFF111A24),
  ),
  Palette(
    id: 'sepia',
    labelKey: 'settings.themeSepia',
    dark: false,
    bg: Color(0xFFF2E9D8),
    proBg: Color(0xFFE8DCC6),
    surface: Color(0xFFE8DCC6),
    card: Color(0xFFFBF4E4),
    keyBar: Color(0xFFEDE1C9),
    chip: Color(0xFFEAD8B5),
    chipText: Color(0xFF6B430F),
    text: Color(0xFF3B3226),
    muted: Color(0xFF7A6A55),
    divider: Color(0xFFE0D3B8),
    border: Color(0xFFD6C7A8),
    number: Color(0xFF9A5B13),
    income: Color(0xFF4C7A34),
    danger: Color(0xFFB23A2E),
    totalDot: Color(0xFF9A5B13),
    totalTint: Color(0xFFF3E4C8),
    activeRow: Color(0xFFEDE1C9),
  ),
  Palette(
    id: 'ocean',
    labelKey: 'settings.themeOcean',
    dark: true,
    bg: Color(0xFF0B1F2A),
    proBg: Color(0xFF081820),
    surface: Color(0xFF102A38),
    card: Color(0xFF102A38),
    keyBar: Color(0xFF0B1F2A),
    chip: Color(0xFF15566E),
    chipText: Color(0xFFD7EAF3),
    text: Color(0xFFD7EAF3),
    muted: Color(0xFF7FA3B5),
    divider: Color(0xFF1E4356),
    border: Color(0xFF265469),
    number: Color(0xFF4CC9F0),
    income: Color(0xFF56D364),
    danger: Color(0xFFFF7B72),
    totalDot: Color(0xFF4CC9F0),
    totalTint: Color(0xFF0E3445),
    activeRow: Color(0xFF123443),
  ),
  Palette(
    id: 'forest',
    labelKey: 'settings.themeForest',
    dark: true,
    bg: Color(0xFF0B1A12),
    proBg: Color(0xFF08140E),
    surface: Color(0xFF12291C),
    card: Color(0xFF12291C),
    keyBar: Color(0xFF0B1A12),
    chip: Color(0xFF1B4A2F),
    chipText: Color(0xFFDDF5E6),
    text: Color(0xFFE3F1E7),
    muted: Color(0xFF8FB8A0),
    divider: Color(0xFF1E4030),
    border: Color(0xFF2A5741),
    number: Color(0xFF5BD68A),
    income: Color(0xFF7BE495),
    danger: Color(0xFFFF7B72),
    totalDot: Color(0xFF5BD68A),
    totalTint: Color(0xFF163524),
    activeRow: Color(0xFF143020),
  ),
  Palette(
    id: 'rose',
    labelKey: 'settings.themeRose',
    dark: false,
    bg: Color(0xFFFFF5F7),
    proBg: Color(0xFFFBE8EE),
    surface: Color(0xFFFDEAF0),
    card: Color(0xFFFFFFFF),
    keyBar: Color(0xFFFFF5F7),
    chip: Color(0xFFFBD5E1),
    chipText: Color(0xFF9C1149),
    text: Color(0xFF3B1F28),
    muted: Color(0xFF8A6570),
    divider: Color(0xFFF3D5DE),
    border: Color(0xFFEEC2CE),
    number: Color(0xFFC2185B),
    income: Color(0xFF2E7D32),
    danger: Color(0xFFC62828),
    totalDot: Color(0xFFAD1457),
    totalTint: Color(0xFFFCE4EC),
    activeRow: Color(0xFFFDE7EE),
  ),
  Palette(
    id: 'sand',
    labelKey: 'settings.themeSand',
    dark: false,
    bg: Color(0xFFF7F1E7),
    proBg: Color(0xFFEFE6D8),
    surface: Color(0xFFEFE6D8),
    card: Color(0xFFFFFDF9),
    keyBar: Color(0xFFF7F1E7),
    chip: Color(0xFFEADCC7),
    chipText: Color(0xFF6B430F),
    text: Color(0xFF3A2F23),
    muted: Color(0xFF7C6A56),
    divider: Color(0xFFE2D5C2),
    border: Color(0xFFD6C4AC),
    number: Color(0xFF8A5A1B),
    income: Color(0xFF3F7A3F),
    danger: Color(0xFFB23A2E),
    totalDot: Color(0xFF9A5B13),
    totalTint: Color(0xFFF3E7D5),
    activeRow: Color(0xFFEFE3D1),
  ),
  Palette(
    id: 'midnight',
    labelKey: 'settings.themeMidnight',
    dark: true,
    bg: Color(0xFF000000),
    proBg: Color(0xFF000000),
    surface: Color(0xFF101014),
    card: Color(0xFF0A0A0C),
    keyBar: Color(0xFF000000),
    chip: Color(0xFF1B1B33),
    chipText: Color(0xFFD6D6FF),
    text: Color(0xFFF5F5F7),
    muted: Color(0xFF9A9AA5),
    divider: Color(0xFF202027),
    border: Color(0xFF2C2C36),
    number: Color(0xFF7C9CFF),
    income: Color(0xFF4ADE80),
    danger: Color(0xFFFF6B6B),
    totalDot: Color(0xFFA78BFA),
    totalTint: Color(0xFF151327),
    activeRow: Color(0xFF121218),
  ),
];

const List<String> paletteIds = [
  'auto',
  'light',
  'dark',
  'dimmed',
  'contrast',
  'sepia',
  'ocean',
  'forest',
  'rose',
  'sand',
  'midnight',
];

Palette? getPalette(String id) {
  if (id == 'auto') return null;
  for (final p in palettes) {
    if (p.id == id) return p;
  }
  return null;
}

AppColors applyPalette(AppColors base, Palette p) => base.copyWith(
      bg: p.bg,
      proBg: p.proBg,
      surface: p.surface,
      keyBar: p.keyBar,
      text: p.text,
      textSecondary: p.muted,
      textBody: p.text,
      divider: p.divider,
      border: p.border,
      accent: p.number,
      accentSoft: p.chip,
      accentSoftText: p.chipText,
      income: p.income,
      totalDot: p.totalDot,
      totalTint: p.totalTint,
      chipText: p.chipText,
      thumbLetter: lightColors.thumbLetter,
      activeRow: p.activeRow,
      danger: p.danger,
      white: lightColors.white,
      card: p.card,
      scrim: p.dark ? darkColors.scrim : lightColors.scrim,
      priceSheetScrim: p.dark ? darkColors.priceSheetScrim : lightColors.priceSheetScrim,
      menuDivider: p.divider,
    );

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
