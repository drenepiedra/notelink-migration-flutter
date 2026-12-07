import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/evaluator.dart';
import '../core/models.dart';
import '../core/note_calc.dart';
import '../core/store.dart';
import '../core/time_utils.dart';
import '../theme/app_theme.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final t = store.strings;
    final colors = AppTheme.of(context).colors;
    final linksById = {for (final link in store.links) link.id: link};
    final notes = [...store.notes]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final trash = [...store.trash]..sort((a, b) => b.deletedAt.compareTo(a.deletedAt));

    ({double? value, String? currency}) totalOf(Note note) {
      final calc = computeNote(note, linksById);
      return (value: calc.spent, currency: calc.currency);
    }

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.chevron_left, size: 24, color: colors.text),
          tooltip: t.t('a11y.back'),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          t.t('history.title'),
          style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w800, fontSize: 18, color: colors.text),
        ),
        centerTitle: true,
        backgroundColor: colors.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: colors.divider),
        ),
      ),
      body: ListView(
        padding: EdgeInsets.only(bottom: 20 + MediaQuery.paddingOf(context).bottom),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
            child: Text(
              t.t('history.notes'),
              style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 12, color: colors.textSecondary),
            ),
          ),
          if (notes.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Text(
                t.t('history.empty'),
                style: TextStyle(fontFamily: 'Manrope', fontSize: 14, color: colors.textSecondary),
              ),
            ),
          ...notes.map((note) {
            final total = totalOf(note);
            return InkWell(
              onTap: () {
                store.selectTab(note.id);
                Navigator.pop(context);
              },
              child: Container(
                constraints: const BoxConstraints(minHeight: 56),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: colors.divider))),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            note.name,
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
                            dateLabel(note.createdAt, store.language),
                            style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11, color: colors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    if (total.value != null)
                      Text(
                        formatCurrency(total.value!, total.currency, store.showCents),
                        style: TextStyle(
                          fontFamily: 'JetBrainsMono',
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: colors.accent,
                        ),
                      ),
                  ],
                ),
              ),
            );
          }),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
            child: Text(
              t.t('history.trash'),
              style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 12, color: colors.textSecondary),
            ),
          ),
          if (trash.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Text(
                t.t('history.trashEmpty'),
                style: TextStyle(fontFamily: 'Manrope', fontSize: 14, height: 1.4, color: colors.textSecondary),
              ),
            ),
          ...trash.map((item) {
            final total = totalOf(item.note);
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: colors.divider))),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.note.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: colors.text,
                          ),
                        ),
                        Text(
                          dateLabel(item.deletedAt, store.language),
                          style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11, color: colors.textSecondary),
                        ),
                        if (total.value != null)
                          Text(
                            formatCurrency(total.value!, total.currency, store.showCents),
                            style: TextStyle(
                              fontFamily: 'JetBrainsMono',
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                              color: colors.textSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () {
                      store.restoreNote(item.note.id);
                      Navigator.pop(context);
                    },
                    style: TextButton.styleFrom(
                      backgroundColor: colors.accentSoft,
                      foregroundColor: colors.accentSoftText,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      minimumSize: const Size(0, 40),
                    ),
                    child: Text(
                      t.t('history.restore'),
                      style: const TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                  ),
                  IconButton(
                    tooltip: t.t('history.deleteForever'),
                    icon: Icon(Icons.delete_outline, size: 20, color: colors.danger),
                    onPressed: () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: Text(t.t('history.confirmTitle')),
                          content: Text('“${item.note.name}”\n${t.t('history.confirmBody')}'),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(context, false), child: Text(t.t('sheet.cancel'))),
                            TextButton(
                              onPressed: () => Navigator.pop(context, true),
                              child: Text(t.t('history.deleteForever'), style: TextStyle(color: colors.danger)),
                            ),
                          ],
                        ),
                      );
                      if (confirmed == true) store.deleteNoteForever(item.note.id);
                    },
                  ),
                ],
              ),
            );
          }),
          SizedBox(height: 20 + MediaQuery.paddingOf(context).bottom),
        ],
      ),
    );
  }
}
