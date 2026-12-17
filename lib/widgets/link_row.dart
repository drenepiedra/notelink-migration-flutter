import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/evaluator.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/sources.dart';
import '../theme/app_theme.dart';
import 'common.dart';

class LinkRow extends StatelessWidget {
  final SavedLink link;
  final String timeText;
  final bool showCents;
  final AppStrings strings;
  final VoidCallback onOpen;
  final VoidCallback onCopy;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  const LinkRow({
    super.key,
    required this.link,
    required this.timeText,
    required this.showCents,
    required this.strings,
    required this.onOpen,
    required this.onCopy,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return Dismissible(
      key: ValueKey('link-${link.id}'),
      direction: DismissDirection.horizontal,
      background: _SwipeAction(
        color: colors.accent,
        icon: Icons.edit_outlined,
        alignment: Alignment.centerLeft,
        label: strings.t('a11y.editLink'),
      ),
      secondaryBackground: _SwipeAction(
        color: colors.danger,
        icon: Icons.delete_outline,
        alignment: Alignment.centerRight,
        label: strings.t('a11y.deleteLink'),
      ),
      // Swipe right → edit, swipe left → delete. Editing opens the sheet while
      // the row springs back; deleting lets the Dismissible finish its slide
      // and removes the link from the store in onDismissed.
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          HapticFeedback.selectionClick();
          onEdit();
          return false;
        }
        HapticFeedback.mediumImpact();
        return true;
      },
      onDismissed: (direction) {
        onDelete();
      },
      child: InkWell(
        onTap: onOpen,
        child: Container(
          constraints: const BoxConstraints(minHeight: 72),
          padding: const EdgeInsets.only(left: 16, right: 4),
          decoration: BoxDecoration(
            color: colors.bg,
            border: Border(bottom: BorderSide(color: colors.divider, width: 1)),
          ),
          child: Row(
            children: [
              LinkThumb(title: link.title, imageUrl: link.imageUrl, tint: link.tint, size: 48, radius: 10),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (link.pinned)
                          Padding(
                            padding: const EdgeInsets.only(right: 4),
                            child: Icon(Icons.push_pin, size: 13, color: colors.accent),
                          ),
                        Flexible(
                          child: Text(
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
                        ),
                        const SizedBox(width: 5),
                        SourceBadge(domain: link.domain),
                        if (link.price != null) ...[
                          const SizedBox(width: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                              color: colors.totalTint,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              formatCurrency(link.price!, link.currency, showCents),
                              maxLines: 1,
                              style: TextStyle(
                                fontFamily: 'JetBrainsMono',
                                fontWeight: FontWeight.w700,
                                fontSize: 10,
                                color: colors.chipText,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${link.domain} · $timeText',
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
              IconButton44(
                icon: Icons.copy_rounded,
                size: 20,
                color: colors.textSecondary,
                tooltip: strings.t('a11y.copyLink'),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: link.url));
                  onCopy();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SwipeAction extends StatelessWidget {
  final Color color;
  final IconData icon;
  final Alignment alignment;
  final String label;
  const _SwipeAction({
    required this.color,
    required this.icon,
    required this.alignment,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 72,
      color: color,
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 22),
      child: Semantics(
        label: label,
        child: Icon(icon, color: Colors.white, size: 22),
      ),
    );
  }
}

class SourceFilterBar extends StatelessWidget {
  final List<LinkSource> categories;
  final String? selected;
  final String allLabel;
  final ValueChanged<String?> onSelect;
  const SourceFilterBar({
    super.key,
    required this.categories,
    required this.selected,
    required this.allLabel,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    final chips = <({String? id, String label, Color color, Color textColor})>[
      (id: null, label: allLabel, color: colors.accent, textColor: colors.white),
      ...categories.map((c) => (
            id: c.id,
            label: c.label,
            color: c.color != null ? colorFromHex(c.color!) : colors.surface,
            textColor: c.color != null
                ? colorFromHex(c.textColor ?? '#FFFFFF')
                : colors.text,
          )),
    ];
    return SizedBox(
      height: 50,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        itemCount: chips.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final chip = chips[index];
          final active = selected == chip.id;
          return Material(
            color: active ? chip.color : colors.bg,
            borderRadius: BorderRadius.circular(999),
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => onSelect(chip.id),
              child: Container(
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: active ? chip.color : colors.border),
                ),
                child: Text(
                  chip.label,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    color: active ? chip.textColor : colors.textSecondary,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
