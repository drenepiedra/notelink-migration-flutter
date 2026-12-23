import 'package:flutter/material.dart';

import '../core/share_content.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// Card rendered off-screen and captured as the image shared from the app.
///
/// Whole note: app logo, note title, then every line with its value.
/// Single line: app logo and that line only.
class ShareCard extends StatelessWidget {
  final String appName;
  final String? title;
  final List<ShareLineData> lines;
  final bool single;

  const ShareCard({
    super.key,
    required this.appName,
    this.title,
    required this.lines,
    this.single = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = AppTheme.of(context);
    final colors = theme.colors;
    final dark = theme.dark;
    final trimmedTitle = title?.trim() ?? '';
    return Container(
      width: 320,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.divider, width: 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppMark(size: 28),
              const SizedBox(width: 8),
              Text(
                appName,
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                  color: colors.text,
                  decoration: TextDecoration.none,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (single)
            _SingleLine(
              line: lines.isNotEmpty ? lines.first : const ShareLineData(text: ''),
              colors: colors,
              dark: dark,
            )
          else ...[
            if (trimmedTitle.isNotEmpty) ...[
              Text(
                trimmedTitle,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontWeight: FontWeight.w800,
                  fontSize: 19,
                  height: 1.25,
                  color: colors.text,
                  decoration: TextDecoration.none,
                ),
              ),
              const SizedBox(height: 10),
            ],
            for (final line in lines)
              _ListRow(line: line, colors: colors, dark: dark),
          ],
        ],
      ),
    );
  }
}

Color _textColor(ShareLineData line, AppColors colors) {
  if (line.muted) return colors.textSecondary;
  if (line.balance) return colors.totalDot;
  if (line.incomeText) return colors.income;
  return colors.text;
}

Color _valueColor(ShareLineData line, AppColors colors, bool dark, {required bool single}) {
  if (line.negative) return colors.danger;
  if (line.balance) return dark ? colors.white : colors.totalDot;
  if (line.incomeValue) return colors.income;
  if (!single && line.strongValue) return colors.text;
  return colors.accent;
}

class _ListRow extends StatelessWidget {
  final ShareLineData line;
  final AppColors colors;
  final bool dark;
  const _ListRow({required this.line, required this.colors, required this.dark});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (line.number != null) ...[
            SizedBox(
              width: 20,
              child: Text(
                '${line.number}',
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontFamily: 'JetBrainsMono',
                  fontWeight: FontWeight.w500,
                  fontSize: 11.5,
                  color: colors.textSecondary,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              line.text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontWeight: line.bold ? FontWeight.w700 : FontWeight.w500,
                fontSize: 14.5,
                height: 1.3,
                color: _textColor(line, colors),
                decoration: TextDecoration.none,
              ),
            ),
          ),
          if (line.value != null) ...[
            const SizedBox(width: 10),
            Container(
              padding: line.incomeValue ? const EdgeInsets.symmetric(horizontal: 6, vertical: 1) : EdgeInsets.zero,
              decoration: line.incomeValue
                  ? BoxDecoration(color: incomeBadge(colors, dark), borderRadius: BorderRadius.circular(6))
                  : null,
              child: Text(
              line.value!,
              maxLines: 1,
              style: TextStyle(
                fontFamily: 'JetBrainsMono',
                fontWeight: line.strongValue && !line.incomeValue && !line.balance
                    ? FontWeight.w700
                    : FontWeight.w500,
                fontSize: 13.5,
                color: line.incomeValue ? incomeBadgeText(colors, dark) : _valueColor(line, colors, dark, single: false),
                decoration: TextDecoration.none,
              ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SingleLine extends StatelessWidget {
  final ShareLineData line;
  final AppColors colors;
  final bool dark;
  const _SingleLine({required this.line, required this.colors, required this.dark});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          line.text,
          style: TextStyle(
            fontFamily: 'Manrope',
            fontWeight: line.bold ? FontWeight.w700 : FontWeight.w500,
            fontSize: 16,
            height: 1.3,
            color: _textColor(line, colors),
            decoration: TextDecoration.none,
          ),
        ),
        if (line.value != null) ...[
          const SizedBox(height: 8),
          Text(
            line.value!,
            style: TextStyle(
              fontFamily: 'JetBrainsMono',
              fontWeight: FontWeight.w700,
              fontSize: 23,
              color: _valueColor(line, colors, dark, single: true),
              decoration: TextDecoration.none,
            ),
          ),
        ],
      ],
    );
  }
}
