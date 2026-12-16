import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import 'common.dart';

/// Shows the Instagram-style line menu: the screen behind is blurred and
/// dimmed, the pressed line lifts into a floating card and the actions appear
/// right next to it. Tapping the blurred backdrop dismisses it.
Future<void> showLineActionMenu(
  BuildContext context, {
  required Rect? anchor,
  required Widget preview,
  required List<MenuAction> actions,
  required String dismissLabel,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: dismissLabel,
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (context, animation, secondaryAnimation) => _LineActionOverlay(
      anchor: anchor,
      preview: preview,
      actions: actions,
      dismissLabel: dismissLabel,
    ),
  );
}

class _LineActionOverlay extends StatelessWidget {
  final Rect? anchor;
  final Widget preview;
  final List<MenuAction> actions;
  final String dismissLabel;
  const _LineActionOverlay({
    required this.anchor,
    required this.preview,
    required this.actions,
    required this.dismissLabel,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    final media = MediaQuery.of(context);
    final size = media.size;
    final anchorCenter = anchor == null ? null : anchor!.center.dy / size.height;
    // Keep the block near the pressed row without ever letting it overflow.
    final alignment = Alignment(0, ((anchorCenter ?? 0.5) * 2 - 1).clamp(-1.0, 1.0) * 0.82);

    final shadows = [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.3),
        blurRadius: 26,
        spreadRadius: 1,
        offset: const Offset(0, 10),
      ),
    ];

    // Instagram-style: the lifted line and the actions are two separate
    // floating surfaces (a "tooltip" under/over the line), not one sheet.
    final previewCard = Container(
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(16),
        boxShadow: shadows,
      ),
      clipBehavior: Clip.antiAlias,
      child: preview,
    );

    final menuCard = Container(
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(16),
        boxShadow: shadows,
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        padding: EdgeInsets.zero,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < actions.length; i++)
              _MenuOption(
                action: actions[i],
                last: i == actions.length - 1,
                onTap: () {
                  final action = actions[i].onTap;
                  Navigator.of(context).pop();
                  action();
                },
              ),
          ],
        ),
      ),
    );

    final block = ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: 420,
        maxHeight: size.height - media.padding.top - media.padding.bottom - 32,
      ),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 210),
        curve: Curves.easeOutCubic,
        builder: (context, value, child) => Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, (1 - value) * 14),
            child: Transform.scale(scale: 0.97 + value * 0.03, child: child),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            previewCard,
            const SizedBox(height: 10),
            Flexible(fit: FlexFit.loose, child: menuCard),
          ],
        ),
      ),
    );

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(context).pop(),
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: ColoredBox(color: colors.scrim.withValues(alpha: 0.62)),
              ),
            ),
          ),
          Positioned.fill(
            child: SafeArea(
              minimum: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Align(alignment: alignment, child: block),
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuOption extends StatelessWidget {
  final MenuAction action;
  final bool last;
  final VoidCallback onTap;
  const _MenuOption({required this.action, required this.last, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    final foreground = action.danger ? colors.danger : colors.text;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            border: last ? null : Border(bottom: BorderSide(color: colors.menuDivider, width: 0.7)),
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
                    color: foreground,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
              Icon(action.icon, size: 20, color: foreground),
            ],
          ),
        ),
      ),
    );
  }
}

/// The lifted copy of the pressed line shown above the action list.
class LineMenuPreview extends StatelessWidget {
  final int number;
  final String text;
  final String? subtitle;
  final String? value;
  final Color? valueColor;
  final bool bold;
  final bool total;
  final bool pinned;
  final bool mutedText;
  final Widget? leading;
  const LineMenuPreview({
    super.key,
    required this.number,
    required this.text,
    this.subtitle,
    this.value,
    this.valueColor,
    this.bold = false,
    this.total = false,
    this.pinned = false,
    this.mutedText = false,
    this.leading,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return Container(
      constraints: const BoxConstraints(minHeight: 60),
      padding: const EdgeInsets.only(left: 2, right: 16, top: 8, bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (pinned)
                  Padding(
                    padding: const EdgeInsets.only(right: 3),
                    child: Icon(Icons.push_pin, size: 11, color: colors.accent),
                  ),
                Text(
                  '$number',
                  style: TextStyle(
                    fontFamily: 'JetBrainsMono',
                    fontWeight: FontWeight.w500,
                    fontSize: 12,
                    color: colors.textSecondary,
                    decoration: TextDecoration.none,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (leading != null) ...[leading!, const SizedBox(width: 10)],
          if (total)
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(color: colors.totalDot, shape: BoxShape.circle),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 16,
                    color: mutedText ? colors.textSecondary : colors.text,
                    decoration: TextDecoration.none,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: 11,
                      color: colors.textSecondary,
                      decoration: TextDecoration.none,
                    ),
                  ),
              ],
            ),
          ),
          if (value != null) ...[
            const SizedBox(width: 10),
            Text(
              value!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'JetBrainsMono',
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                fontSize: 15,
                color: valueColor ?? colors.accent,
                decoration: TextDecoration.none,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
