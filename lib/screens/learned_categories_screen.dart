import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/categories.dart';
import '../core/store.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/expense_sheets.dart';

/// The words whose category the user corrected: change or forget them here.
class LearnedCategoriesScreen extends StatelessWidget {
  const LearnedCategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final t = store.strings;
    final colors = AppTheme.of(context).colors;
    final words = store.categoryOverrides.keys.toList()..sort();
    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: colors.bg,
        leading: IconButton(
          icon: Icon(Icons.chevron_left, size: 26, color: colors.accent),
          tooltip: t.t('a11y.back'),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          t.t('money.learned'),
          style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 16, color: colors.text),
        ),
        centerTitle: true,
      ),
      body: words.isEmpty
          ? Center(child: EmptyState(icon: Icons.sell_outlined, message: t.t('money.learnedEmpty')))
          : ListView(
              padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + MediaQuery.paddingOf(context).bottom),
              children: [
                Text(
                  t.t('money.learnedHelp'),
                  style: TextStyle(fontFamily: 'Manrope', fontSize: 13, height: 1.4, color: colors.textSecondary),
                ),
                const SizedBox(height: 10),
                for (final word in words)
                  InkWell(
                    onTap: () async {
                      final picked = await showCategoryPicker(context);
                      if (picked != null) store.setCategoryOverride(word, picked.id);
                    },
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              word,
                              style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 14, color: colors.text),
                            ),
                          ),
                          const SizedBox(width: 10),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 170),
                            child: Text(
                              categoryById(store.categoryOverrides[word]!).name(store.language),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w600, fontSize: 14, color: colors.accent),
                            ),
                          ),
                          IconButton(
                            tooltip: t.t('money.forget'),
                            icon: Icon(Icons.close, size: 17, color: colors.textSecondary),
                            onPressed: () => store.removeCategoryOverride(word),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
