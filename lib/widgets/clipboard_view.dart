import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/models.dart';
import '../core/sources.dart';
import '../core/store.dart';
import '../core/time_utils.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/link_row.dart';
import '../widgets/link_sheets.dart';
import '../widgets/tip_card.dart';

class ClipboardView extends StatefulWidget {
  const ClipboardView({super.key});

  @override
  State<ClipboardView> createState() => _ClipboardViewState();
}

class _ClipboardViewState extends State<ClipboardView> {
  String? _sourceFilter;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final t = store.strings;
    final colors = AppTheme.of(context).colors;
    final categories = sourceCategories(store.links.map((l) => l.domain));
    if (_sourceFilter != null && !categories.any((c) => c.id == _sourceFilter)) {
      _sourceFilter = null;
    }
    final visible = _sourceFilter == null
        ? store.links
        : store.links.where((l) => sourceOf(l.domain).id == _sourceFilter).toList();
    final pinned = visible.where((l) => l.pinned).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final unpinned = visible.where((l) => !l.pinned).toList();
    final groups = <String, List<SavedLink>>{};
    for (final link in unpinned) {
      final group = dayGroupOf(link.createdAt);
      groups.putIfAbsent(group, () => []).add(link);
    }

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border(bottom: BorderSide(color: colors.divider)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.t('clipboard.save'),
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: colors.text,
                      ),
                    ),
                    Text(
                      t.t('clipboard.saveSubtitle'),
                      style: TextStyle(fontFamily: 'Manrope', fontSize: 12, color: colors.textSecondary),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: store.saveLinksEnabled,
                onChanged: store.setSaveLinksEnabled,
              ),
            ],
          ),
        ),
        if (categories.length > 1)
          SourceFilterBar(
            categories: categories,
            selected: _sourceFilter,
            allLabel: t.t('clipboard.all'),
            onSelect: (id) => setState(() => _sourceFilter = id),
          ),
        if (store.pendingTips.contains('links')) const TipCard(id: 'links'),
        if (store.links.isEmpty)
          EmptyState(icon: Icons.content_paste_outlined, message: t.t('clipboard.empty'))
        else ...[
          if (pinned.isNotEmpty) ...[
            _GroupLabel(label: t.t('clipboard.pinned')),
            ...pinned.map((link) => _row(link)),
          ],
          for (final group in ['today', 'yesterday', 'older'])
            if ((groups[group] ?? const []).isNotEmpty) ...[
              _GroupLabel(
                label: group == 'older'
                    ? groupLabel('older', timestamp: groups[group]!.first.createdAt, language: store.language)
                    : groupLabel(group, language: store.language),
              ),
              ...groups[group]!.map((link) => _row(link)),
            ],
          SizedBox(height: 24 + MediaQuery.paddingOf(context).bottom),
        ],
      ],
    );
  }

  Widget _row(SavedLink link) {
    final store = context.read<AppStore>();
    final t = store.strings;
    return LinkRow(
      key: ValueKey(link.id),
      link: link,
      timeText: timeLabel(link.createdAt, store.language),
      showCents: store.showCents,
      strings: t,
      onOpen: () => showLinkDetailSheet(context, link: link, fromNote: false),
      onCopy: () => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t.t('a11y.copyLink')), duration: const Duration(seconds: 1)),
      ),
      onEdit: () => showLinkEditSheet(context, link),
      onDelete: () => store.deleteLink(link.id),
    );
  }
}

class _GroupLabel extends StatelessWidget {
  final String label;
  const _GroupLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return Container(
      height: 32,
      alignment: Alignment.bottomLeft,
      padding: const EdgeInsets.only(left: 16, bottom: 4),
      color: colors.bg,
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'Manrope',
          fontWeight: FontWeight.w700,
          fontSize: 12,
          color: colors.textSecondary,
        ),
      ),
    );
  }
}
