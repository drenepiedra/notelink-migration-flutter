import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../core/currency.dart';
import '../core/sources.dart';
import '../theme/app_theme.dart';

Color colorFromHex(String hex, {Color fallback = Colors.grey}) {
  var value = hex.replaceAll('#', '').trim();
  if (value.length == 6) value = 'FF$value';
  final parsed = int.tryParse(value, radix: 16);
  return parsed == null ? fallback : Color(parsed);
}

class AppMark extends StatelessWidget {
  final double size;
  const AppMark({super.key, this.size = 32});

  @override
  Widget build(BuildContext context) {
    final theme = AppTheme.of(context);
    final colors = theme.colors;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colors.text,
        borderRadius: BorderRadius.circular(size * 0.25),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _line(colors, size, 0.5, alignStart: false),
          SizedBox(height: size * 0.12),
          _line(colors, size, 0.5, alignStart: false),
          SizedBox(height: size * 0.12),
          _line(colors, size, 0.34, alignStart: true, accent: true),
        ],
      ),
    );
  }

  Widget _line(AppColors colors, double size, double widthFactor,
      {required bool alignStart, bool accent = false}) {
    final width = size * widthFactor;
    final line = Container(
      width: width,
      height: size * 0.08,
      decoration: BoxDecoration(
        color: accent ? colors.accent : colors.bg,
        borderRadius: BorderRadius.circular(2),
      ),
    );
    if (!alignStart) return line;
    return Padding(
      padding: EdgeInsets.only(left: size * 0.25),
      child: Align(alignment: Alignment.centerLeft, child: line),
    );
  }
}

class IconButton44 extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Color? color;
  final double size;
  const IconButton44({
    super.key,
    required this.icon,
    this.onPressed,
    this.tooltip,
    this.color,
    this.size = 22,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    final button = InkResponse(
      onTap: onPressed == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onPressed!();
            },
      radius: 22,
      child: SizedBox(
        width: 44,
        height: 44,
        child: Icon(icon, size: size, color: color ?? colors.text),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}

class AppTopBar extends StatelessWidget {
  final VoidCallback onMenu;
  final VoidCallback? onSearch;
  final VoidCallback onSettings;
  final String menuLabel;
  final String searchLabel;
  final String settingsLabel;
  final bool modern;
  const AppTopBar({
    super.key,
    required this.onMenu,
    this.onSearch,
    required this.onSettings,
    required this.menuLabel,
    required this.searchLabel,
    required this.settingsLabel,
    this.modern = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return Container(
      height: 56,
      color: modern ? colors.proBg : colors.bg,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          IconButton44(icon: Icons.menu, onPressed: onMenu, tooltip: menuLabel),
          const Spacer(),
          if (onSearch != null)
            IconButton44(icon: Icons.search, onPressed: onSearch, tooltip: searchLabel),
          IconButton44(icon: Icons.more_vert, onPressed: onSettings, tooltip: settingsLabel),
        ],
      ),
    );
  }
}

/// Flag of a currency's country. A drawing and not an emoji, because Windows
/// shows flag emojis as letters.
class CurrencyFlag extends StatelessWidget {
  final String code;
  final double width;
  const CurrencyFlag(this.code, {super.key, this.width = 24});

  @override
  Widget build(BuildContext context) {
    final country = currencies[code]?.country;
    if (country == null) return SizedBox(width: width);
    // The thin edge keeps white flags visible on light themes.
    return Container(
      width: width,
      height: width * 0.75,
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: AppTheme.of(context).colors.text.withValues(alpha: 0.14), width: 0.8),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: SvgPicture.asset('assets/flags/$country.svg', fit: BoxFit.cover, excludeFromSemantics: true),
      ),
    );
  }
}

class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return Container(
      width: 40,
      height: 4,
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: colors.border,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}

class SheetHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final VoidCallback onClose;
  final String closeLabel;
  final Widget? leading;
  const SheetHeader({
    super.key,
    required this.title,
    this.subtitle,
    required this.onClose,
    required this.closeLabel,
    this.leading,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (leading != null) ...[leading!, const SizedBox(width: 8)],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontWeight: FontWeight.w800,
                  fontSize: 20,
                  color: colors.text,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 13,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
        IconButton44(icon: Icons.close, onPressed: onClose, tooltip: closeLabel, size: 20),
      ],
    );
  }
}

class SectionLabel extends StatelessWidget {
  final String text;
  const SectionLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return Text(
      text.toUpperCase(),
      style: TextStyle(
        fontFamily: 'Manrope',
        fontWeight: FontWeight.w700,
        fontSize: 11,
        letterSpacing: 0.5,
        color: colors.textSecondary,
      ),
    );
  }
}

class SourceBadge extends StatelessWidget {
  final String domain;
  const SourceBadge({super.key, required this.domain});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    final source = sourceOf(domain);
    final background = source.color != null
        ? colorFromHex(source.color!)
        : source.adaptive
            ? colors.text
            : colors.surface;
    final foreground = source.color != null
        ? colorFromHex(source.textColor ?? '#FFFFFF')
        : source.adaptive
            ? colors.bg
            : colors.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(6)),
      child: Text(
        source.label,
        maxLines: 1,
        overflow: TextOverflow.clip,
        style: TextStyle(
          fontFamily: 'Manrope',
          fontWeight: FontWeight.w700,
          fontSize: 10,
          color: foreground,
        ),
      ),
    );
  }
}

class LinkThumb extends StatelessWidget {
  final String title;
  final String? imageUrl;
  final String tint;
  final double size;
  final double radius;
  const LinkThumb({
    super.key,
    required this.title,
    this.imageUrl,
    required this.tint,
    this.size = 48,
    this.radius = 10,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    final letter = title.trim().isEmpty ? '?' : title.trim()[0].toUpperCase();
    final placeholder = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colorFromHex(tint, fallback: colors.surface),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Text(
        letter,
        style: TextStyle(
          fontFamily: 'Manrope',
          fontWeight: FontWeight.w800,
          fontSize: size * 0.42,
          color: colors.thumbLetter,
        ),
      ),
    );
    if (imageUrl == null || imageUrl!.trim().isEmpty) return placeholder;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.network(
        imageUrl!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => placeholder,
        loadingBuilder: (context, child, progress) => progress == null ? child : placeholder,
      ),
    );
  }
}

class MenuSheet extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<MenuAction> actions;
  final String closeLabel;
  final Widget? header;
  const MenuSheet({
    super.key,
    required this.title,
    this.subtitle,
    required this.actions,
    required this.closeLabel,
    this.header,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(child: SheetHandle()),
            SheetHeader(title: title, subtitle: subtitle, onClose: () => Navigator.pop(context), closeLabel: closeLabel),
            if (header != null) ...[const SizedBox(height: 12), header!],
            const SizedBox(height: 8),
            ...actions.map((action) => InkWell(
                  onTap: () {
                    Navigator.pop(context);
                    action.onTap();
                  },
                  child: Container(
                    height: 48,
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: colors.menuDivider, width: 0.7)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            action.label,
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: action.danger ? colors.danger : colors.text,
                            ),
                          ),
                        ),
                        Icon(action.icon, size: 20, color: action.danger ? colors.danger : colors.text),
                      ],
                    ),
                  ),
                  )),
            ],
          ),
        ),
      ),
    );
  }
}

class MenuAction {
  final String label;
  final IconData icon;
  final bool danger;
  final VoidCallback onTap;
  const MenuAction({required this.label, required this.icon, required this.onTap, this.danger = false});
}

Future<T?> showAppSheet<T>(BuildContext context, Widget child) {
  final colors = AppTheme.of(context).colors;
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    barrierColor: colors.scrim,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    // The sheet paints its own surface so it follows a theme change while it
    // is still open. `useSafeArea` only insets the top; the inner SafeArea
    // keeps buttons above the Android navigation/gesture bar.
    builder: (context) {
      final sheetColors = AppTheme.of(context).colors;
      return AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: sheetColors.card,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        ),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          top: false,
          child: child,
        ),
      );
    },
  );
}

class AppSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  final String? label;
  const AppSwitch({super.key, required this.value, required this.onChanged, this.label});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      toggled: value,
      child: Switch.adaptive(
        value: value,
        onChanged: (v) {
          HapticFeedback.selectionClick();
          onChanged(v);
        },
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  final Widget? action;
  const EmptyState({super.key, required this.icon, required this.message, this.action});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 56, 32, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 30, color: colors.textSecondary),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 14,
              height: 1.4,
              color: colors.textSecondary,
            ),
          ),
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    );
  }
}

class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool secondary;
  final bool danger;
  const PrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.secondary = false,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    final background = danger
        ? colors.danger
        : secondary
            ? colors.surface
            : colors.accent;
    final foreground = secondary ? colors.text : colors.white;
    return Opacity(
      opacity: onPressed == null ? 0.45 : 1,
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onPressed,
          child: Container(
            height: 50,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[Icon(icon, size: 18, color: foreground), const SizedBox(width: 7)],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: foreground,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
