part of 'note_editor.dart';

class _Gutter extends StatelessWidget {
  final int number;
  final bool pinned;
  final bool focused;
  final bool selected;
  final bool selectionMode;
  final bool modern;
  final VoidCallback? onToggleSelect;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  const _Gutter({
    required this.number,
    required this.pinned,
    required this.focused,
    required this.selected,
    required this.selectionMode,
    required this.modern,
    this.onToggleSelect,
    this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    final content = Container(
      width: 40,
      height: modern ? 44 : 38,
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (pinned)
            Padding(
              padding: const EdgeInsets.only(right: 3),
              child: Icon(Icons.push_pin, size: 11, color: colors.accent),
            ),
          if (selectionMode && !pinned)
            InkResponse(
              onTap: onToggleSelect,
              radius: 12,
              child: Container(
                width: 17,
                height: 17,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? colors.accent : Colors.transparent,
                  border: Border.all(color: selected ? colors.accent : colors.border, width: 1.5),
                ),
                child: selected ? Icon(Icons.check, size: 11, color: colors.white) : null,
              ),
            )
          else
            Text(
              '$number',
              style: TextStyle(
                fontFamily: 'JetBrainsMono',
                fontWeight: focused ? FontWeight.w700 : (modern ? FontWeight.w500 : FontWeight.w400),
                fontSize: modern ? 12 : 11.5,
                color: focused ? colors.text : colors.textSecondary.withValues(alpha: modern ? 1 : 0.7),
              ),
            ),
        ],
      ),
    );
    if (selectionMode || (onTap == null && onLongPress == null)) return content;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      onLongPress: onLongPress,
      onSecondaryTap: onLongPress,
      child: content,
    );
  }
}

class _TrailingRow extends StatelessWidget {
  final int number;
  final bool modern;
  final VoidCallback onTap;
  const _TrailingRow({required this.number, required this.modern, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    final gutter = Container(
      width: 40,
      height: modern ? 44 : 38,
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 10),
      child: Text(
        '$number',
        style: TextStyle(
          fontFamily: 'JetBrainsMono',
          fontSize: modern ? 12 : 11.5,
          color: colors.textSecondary.withValues(alpha: modern ? 1 : 0.5),
        ),
      ),
    );
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: BoxConstraints(minHeight: modern ? 44 : 38),
        child: Row(children: [gutter]),
      ),
    );
  }
}

class LinkLineRow extends StatelessWidget {
  final int number;
  final SavedLink link;
  final bool selected;
  final bool selectionMode;
  final bool modern;
  final bool showCents;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  const LinkLineRow({
    super.key,
    required this.number,
    required this.link,
    required this.selected,
    required this.selectionMode,
    required this.modern,
    required this.showCents,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      onSecondaryTap: onLongPress,
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? colors.accentSoft : Colors.transparent,
        ),
        constraints: const BoxConstraints(minHeight: 64),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 40,
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 10),
              child: selectionMode
                  ? Container(
                      width: 17,
                      height: 17,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: selected ? colors.accent : Colors.transparent,
                        border: Border.all(color: selected ? colors.accent : colors.border, width: 1.5),
                      ),
                      child: selected ? Icon(Icons.check, size: 11, color: colors.white) : null,
                    )
                  : Text(
                      '$number',
                      style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 12, color: colors.textSecondary),
                    ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(left: 12, right: 16),
                child: Row(
                  children: [
                    LinkThumb(title: link.title, imageUrl: link.imageUrl, tint: link.tint, size: 40, radius: 8),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            link.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: colors.text,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            link.domain,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'JetBrainsMono',
                              fontSize: 11,
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (link.price != null)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Text(
                          formatCurrency(link.price!, link.currency, showCents),
                          style: TextStyle(
                            fontFamily: 'JetBrainsMono',
                            fontSize: 15,
                            color: colors.accent,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// How far a savings goal is, right below its line.
class _GoalProgress extends StatelessWidget {
  final SavingsGoal goal;
  final double saved;
  final bool showCents;
  final AppStrings strings;
  const _GoalProgress({required this.goal, required this.saved, required this.showCents, required this.strings});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    final ratio = saved / goal.target;
    final reached = ratio >= 1;
    final color = reached ? colors.income : colors.accent;
    String money(double v) => formatCurrency(v, goal.currency, showCents);
    final String text;
    if (reached) {
      text = strings.t('goal.reached', {'saved': money(saved)});
    } else if (saved <= 0) {
      text = strings.t('goal.start', {'name': goal.key.isEmpty ? '' : '${goal.key} '});
    } else {
      text = strings.t('goal.progress', {'saved': money(saved), 'left': money(goal.target - saved)});
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(52, 0, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: ratio.clamp(0, 1).toDouble(),
              minHeight: 6,
              backgroundColor: colors.divider,
              color: color,
            ),
          ),
          const SizedBox(height: 5),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(text, style: TextStyle(fontFamily: 'Manrope', fontSize: 12, color: colors.textSecondary)),
              ),
              const SizedBox(width: 8),
              Text(
                // Rounded down: 100 % only when the goal is really reached.
                '${(ratio * 100 + 1e-9).floor()} %',
                style: TextStyle(fontFamily: 'JetBrainsMono', fontWeight: FontWeight.w700, fontSize: 12, color: color),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WhatIfCard extends StatelessWidget {
  final double? before;
  final double? after;
  final String? currency;
  final bool showCents;
  final AppStrings strings;
  final VoidCallback onAdd;
  final VoidCallback onDiscard;
  const _WhatIfCard({
    required this.before,
    required this.after,
    required this.currency,
    required this.showCents,
    required this.strings,
    required this.onAdd,
    required this.onDiscard,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    final showProjection = before != null && after != null;
    final fits = after == null || after! >= 0;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        border: Border.all(color: colors.accent, width: 1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  strings.t('whatif.ifYouBuy'),
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: colors.text,
                  ),
                ),
              ),
              if (showProjection)
                Text(
                  '${formatCurrency(before!, currency, showCents)} → ${formatCurrency(after!, currency, showCents)}',
                  style: TextStyle(
                    fontFamily: 'JetBrainsMono',
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: fits ? colors.text : colors.danger,
                  ),
                ),
            ],
          ),
          if (!showProjection) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(Icons.warning_amber_rounded, size: 16, color: colors.accent),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    strings.t('whatif.needsIncome'),
                    style: TextStyle(fontFamily: 'Manrope', fontSize: 12, height: 1.35, color: colors.textSecondary),
                  ),
                ),
              ],
            ),
          ],
          if (showProjection) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(fits ? Icons.check : Icons.close, size: 16, color: fits ? colors.income : colors.danger),
                const SizedBox(width: 6),
                Text(
                  fits ? strings.t('whatif.fits') : strings.t('whatif.short'),
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: fits ? colors.income : colors.danger,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: PrimaryButton(label: strings.t('whatif.add'), icon: Icons.add, onPressed: onAdd),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PrimaryButton(label: strings.t('whatif.discard'), secondary: true, onPressed: onDiscard),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class SummaryBar extends StatelessWidget {
  final NoteCalc calc;
  final bool showCents;
  final bool modern;
  const SummaryBar({super.key, required this.calc, required this.showCents, this.modern = false});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    final t = AppStrings.of(context.read<AppStore>().language);
    final negative = calc.balance != null && calc.balance! < 0;
    final spentNegative = calc.spent != null && calc.spent! < 0;
    final incomeNegative = calc.income != null && calc.income! < 0;
    if (!modern) {
      TextStyle label() => TextStyle(
            fontFamily: 'JetBrainsMono',
            fontSize: 10.5,
            letterSpacing: 0.6,
            color: colors.textSecondary,
          );
      TextStyle value(Color color, {bool bold = false}) => TextStyle(
            fontFamily: 'JetBrainsMono',
            fontSize: 12.5,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
            color: color,
          );
      Widget pair(String name, String amount, Color color, {bool bold = false}) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(name.toUpperCase(), style: label()),
              const SizedBox(width: 6),
              Text(amount, style: value(color, bold: bold)),
            ],
          );
      return Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: colors.keyBar,
          border: Border(top: BorderSide(color: colors.divider, width: 1), bottom: BorderSide(color: colors.divider, width: 1)),
        ),
        child: LayoutBuilder(
          builder: (context, box) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: box.maxWidth),
            child: IntrinsicWidth(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                pair(t.t('summary.spent'), formatCurrency(calc.spent ?? 0, calc.currency, showCents),
                    spentNegative ? colors.danger : colors.text),
                if (calc.income != null) ...[
                  const SizedBox(width: 14),
                  pair(t.t('summary.income'), formatCurrency(calc.income!, calc.currency, showCents),
                      incomeNegative ? colors.danger : colors.income),
                ],
                if (calc.balance != null) const SizedBox(width: 14),
                if (calc.balance != null)
                  pair(t.t('summary.balance'), formatCurrency(calc.balance!, calc.currency, showCents),
                      negative ? colors.danger : colors.accent,
                      bold: true),
              ],
            ),
            ),
          ),
        ),
        ),
      );
    }
    final content = Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: EdgeInsets.symmetric(horizontal: modern ? 18 : 16, vertical: 6),
      decoration: modern
          ? BoxDecoration(
              color: colors.card,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            )
          : BoxDecoration(
              border: Border(top: BorderSide(color: colors.divider, width: 1)),
              color: colors.bg,
            ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  t.t('summary.spent'),
                  style: TextStyle(fontFamily: 'Manrope', fontSize: 11, color: colors.textSecondary),
                ),
                Text(
                  formatCurrency(calc.spent ?? 0, calc.currency, showCents),
                  style: TextStyle(
                    fontFamily: 'JetBrainsMono',
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: spentNegative ? colors.danger : colors.totalDot,
                  ),
                ),
              ],
            ),
          ),
          if (calc.income != null)
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    t.t('summary.income'),
                    style: TextStyle(fontFamily: 'Manrope', fontSize: 11, color: colors.textSecondary),
                  ),
                  Text(
                    formatCurrency(calc.income!, calc.currency, showCents),
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: incomeNegative ? colors.danger : colors.income,
                    ),
                  ),
                ],
              ),
            ),
          if (calc.balance != null)
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    t.t('summary.balance'),
                    style: TextStyle(fontFamily: 'Manrope', fontSize: 11, color: colors.textSecondary),
                  ),
                  Text(
                    formatCurrency(calc.balance!, calc.currency, showCents),
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: negative ? colors.danger : colors.accent,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
    return modern ? Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 8), child: content) : content;
  }
}

class QuickKeys extends StatelessWidget {
  final ValueChanged<String> onInsert;
  final VoidCallback? onHelp;
  final VoidCallback? onVoice;
  final bool modern;
  const QuickKeys({super.key, required this.onInsert, this.onHelp, this.onVoice, this.modern = false});

  static const keys = ['+', '−', '×', '÷', '/', '%', '(', ')', '?'];

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    final t = AppStrings.of(context.read<AppStore>().language);
    if (!modern) {
      Widget tile({required Widget child, required VoidCallback onTap, Color? color, double? width}) {
        final box = Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Material(
            color: color ?? colors.card,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              canRequestFocus: false,
              borderRadius: BorderRadius.circular(8),
              onTap: () {
                HapticFeedback.selectionClick();
                onTap();
              },
              child: SizedBox(height: 38, child: Center(child: child)),
            ),
          ),
        );
        return width == null ? Expanded(child: box) : SizedBox(width: width, child: box);
      }

      return TextFieldTapRegion(
        child: Container(
          color: colors.keyBar,
          padding: const EdgeInsets.fromLTRB(8, 7, 8, 7),
          child: Row(
            children: [
              for (final key in keys)
                tile(
                  onTap: () => onInsert(key),
                  child: Text(
                    key,
                    style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 15, color: colors.text),
                  ),
                ),
              if (onVoice != null)
                tile(
                  width: 46,
                  color: colors.accent.withValues(alpha: 0.13),
                  onTap: onVoice!,
                  child: Tooltip(
                    message: t.t('money.voice'),
                    child: Icon(Icons.mic_none, size: 19, color: colors.accent),
                  ),
                ),
              if (onHelp != null)
                tile(
                  width: 34,
                  color: Colors.transparent,
                  onTap: onHelp!,
                  child: Tooltip(
                    message: t.t('commands.title'),
                    child: Icon(Icons.info_outline, size: 17, color: colors.textSecondary),
                  ),
                ),
            ],
          ),
        ),
      );
    }
    return TextFieldTapRegion(
      child: Container(
      height: modern ? 58 : 48,
      padding: modern ? const EdgeInsets.symmetric(horizontal: 8, vertical: 6) : EdgeInsets.zero,
      color: modern ? colors.proBg : colors.keyBar,
      child: Row(
        children: [
          for (final key in keys)
            Expanded(
              child: InkWell(
                canRequestFocus: false,
                onTap: () {
                  HapticFeedback.selectionClick();
                  onInsert(key);
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  margin: modern ? const EdgeInsets.symmetric(horizontal: 2) : EdgeInsets.zero,
                  alignment: Alignment.center,
                  decoration: modern
                      ? BoxDecoration(color: colors.card, borderRadius: BorderRadius.circular(12))
                      : null,
                  child: Text(
                    key,
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontWeight: FontWeight.w500,
                      fontSize: ['%', '(', ')', '/', '?'].contains(key) ? 17 : 20,
                      color: colors.text,
                    ),
                  ),
                ),
              ),
            ),
          if (onVoice != null)
            SizedBox(
              width: 40,
              child: InkWell(
                canRequestFocus: false,
                onTap: () {
                  HapticFeedback.selectionClick();
                  onVoice!();
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  margin: modern ? const EdgeInsets.only(left: 3) : EdgeInsets.zero,
                  alignment: Alignment.center,
                  decoration: modern
                      ? BoxDecoration(color: colors.card, borderRadius: BorderRadius.circular(12))
                      : null,
                  child: Tooltip(
                    message: t.t('money.voice'),
                    child: Icon(Icons.mic_none, size: 20, color: colors.accent),
                  ),
                ),
              ),
            ),
          if (onHelp != null)
            SizedBox(
              width: 38,
              child: InkWell(
                canRequestFocus: false,
                onTap: onHelp,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  margin: modern ? const EdgeInsets.only(left: 3) : EdgeInsets.zero,
                  alignment: Alignment.center,
                  decoration: modern
                      ? BoxDecoration(color: colors.card, borderRadius: BorderRadius.circular(12))
                      : null,
                  child: Tooltip(
                    message: t.t('commands.title'),
                    child: Icon(Icons.info_outline, size: 18, color: colors.textSecondary),
                  ),
                ),
              ),
            ),
        ],
      ),
      ),
    );
  }
}
