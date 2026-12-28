import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/amount_text.dart';
import '../core/amounts.dart';
import '../core/categories.dart';
import '../core/evaluator.dart';
import '../core/expense_summary.dart';
import '../core/models.dart';
import '../core/note_calc.dart';
import '../core/store.dart';
import '../core/time_utils.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// Category shown next to a line's amount (null when the line has none).
ExpenseCategory? lineCategory(AppStore store, NoteCalc calc, NoteLine line, int index) {
  if (index == 0 || !line.isText) return null;
  if (calc.values[index] == null || calc.isTotal[index] || calc.isWhatIf[index]) return null;
  if (RegExp(r'\btotal\b', caseSensitive: false).hasMatch(line.text)) return null;
  if (!calc.isIncome[index] && isBudgetReference(line.text)) return null;
  return categorize(line.text, income: calc.isIncome[index], overrides: store.categoryOverrides);
}

/// True when a line looks like it should carry an amount but none was read
/// ("almuerzo doce cincuenta y algo", "pagué 12 y pico de").
bool lineNotUnderstood(NoteCalc calc, NoteLine line, int index) {
  if (index == 0 || !line.isText) return false;
  final text = line.text.trim();
  if (text.isEmpty || isCommentLine(text) || isSectionHeader(text)) return false;
  if (calc.values[index] != null || calc.isTotal[index] || calc.goals[index] != null) return false;
  final analysis = calc.analyses[index];
  if (analysis != null && analysis.kind != AmountKind.none) return false;
  return RegExp(r'\d').hasMatch(normalizeFreeText(text));
}

String _dateText(DateTime d, String language) => dateLabel(d.millisecondsSinceEpoch, language);

/// Sheet that explains how a line was read, with a quick category fix.
Future<void> showLineInsightSheet(BuildContext context, {required String noteId, required String lineId}) {
  return showAppSheet<void>(context, _LineInsightSheet(noteId: noteId, lineId: lineId));
}

class _LineInsightSheet extends StatelessWidget {
  final String noteId;
  final String lineId;
  const _LineInsightSheet({required this.noteId, required this.lineId});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final t = store.strings;
    final colors = AppTheme.of(context).colors;
    final note = store.noteById(noteId);
    final index = note?.lines.indexWhere((l) => l.id == lineId) ?? -1;
    if (note == null || index < 0) return const SizedBox.shrink();
    final line = note.lines[index];
    final calc = computeNote(note, {for (final l in store.links) l.id: l});
    final value = calc.values[index];
    final category = lineCategory(store, calc, line, index);
    final analysis = calc.analyses[index];
    final date = lineDateOf(line, note);

    Widget row(String label, String value, {Widget? trailing}) => Container(
          constraints: const BoxConstraints(minHeight: 48),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: colors.menuDivider, width: 0.7))),
          child: Row(
            children: [
              SizedBox(
                width: 110,
                child: Text(label, style: TextStyle(fontFamily: 'Manrope', fontSize: 13, color: colors.textSecondary)),
              ),
              Expanded(
                child: Text(
                  value,
                  style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 15, color: colors.text),
                ),
              ),
              ?trailing,
            ],
          ),
        );

    final notUnderstood = lineNotUnderstood(calc, line, index);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: SheetHandle()),
          SheetHeader(
            title: notUnderstood ? t.t('money.notUnderstood') : t.t('money.understood'),
            subtitle: line.text.trim(),
            onClose: () => Navigator.pop(context),
            closeLabel: t.t('a11y.close'),
          ),
          const SizedBox(height: 10),
          if (notUnderstood) ...[
            Text(t.t('money.notUnderstoodHelp'), style: TextStyle(fontFamily: 'Manrope', fontSize: 14, color: colors.text)),
            const SizedBox(height: 8),
            Text(
              t.t('money.examples'),
              style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 13, height: 1.5, color: colors.textSecondary),
            ),
          ] else ...[
            if (value != null)
              row(
                t.t('money.amount'),
                formatCurrency(value, calc.currencies[index], store.showCents),
              )
            else if (analysis?.kind == AmountKind.quantity && analysis?.quantity != null)
              row(t.t('money.quantity'), '×${formatAmount(analysis!.quantity!)}${analysis.unit != null ? ' ${analysis.unit}' : ''}')
            else if (analysis?.kind == AmountKind.range && analysis?.range != null)
              row(t.t('money.range'), '${formatAmount(analysis!.range!.min)}–${formatAmount(analysis.range!.max)}'),
            if (value != null)
              row(t.t('money.type'), calc.isIncome[index] ? t.t('money.incomeType') : t.t('money.expense')),
            if (category != null)
              row(
                t.t('money.category'),
                '${category.emoji}  ${category.name(store.language)}',
                trailing: IconButton(
                  tooltip: t.t('money.changeCategory'),
                  icon: Icon(Icons.edit_outlined, size: 19, color: colors.accent),
                  onPressed: () => _pickCategory(context, store, line.text),
                ),
              ),
            if (value != null)
              row(
                t.t('money.date'),
                '${_dateText(date.date, store.language)} · ${date.fromText ? t.t('money.dateWritten') : t.t('money.dateCreated')}',
              ),
          ],
        ],
      ),
    );
  }

  Future<void> _pickCategory(BuildContext context, AppStore store, String text) async {
    final picked = await showCategoryPicker(context);
    if (picked == null) return;
    final key = categoryKeyFor(text, overrides: store.categoryOverrides);
    if (key == null) return;
    store.setCategoryOverride(key, picked.id);
    if (!context.mounted) return;
    final t = store.strings;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(t.t('money.categoryLearned', {'word': key, 'name': picked.name(store.language)}))),
    );
  }
}

Future<ExpenseCategory?> showCategoryPicker(BuildContext context) {
  final store = context.read<AppStore>();
  final t = store.strings;
  return showAppSheet<ExpenseCategory>(
    context,
    Builder(builder: (context) {
      final colors = AppTheme.of(context).colors;
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(child: SheetHandle()),
            SheetHeader(title: t.t('money.changeCategory'), onClose: () => Navigator.pop(context), closeLabel: t.t('a11y.close')),
            const SizedBox(height: 8),
            for (final c in [...expenseCategories, otherCategory])
              InkWell(
                onTap: () => Navigator.pop(context, c),
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: colors.menuDivider, width: 0.7))),
                  child: Row(
                    children: [
                      Text(c.emoji, style: const TextStyle(fontSize: 18)),
                      const SizedBox(width: 12),
                      Text(
                        c.name(store.language),
                        style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 15, color: colors.text),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
    }),
  );
}

/// Asks for a monthly budget. Returns the amount, 0 to remove, or null when
/// cancelled.
Future<double?> showBudgetDialog(BuildContext context, {required String title, double? current}) {
  final store = context.read<AppStore>();
  final t = store.strings;
  final controller = TextEditingController(text: current != null ? formatAmountForLine(current) : '');
  return showDialog<double>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(hintText: t.t('money.budgetHint')),
        onSubmitted: (_) => Navigator.pop(context, _parseBudget(controller.text)),
      ),
      actions: [
        if (current != null)
          TextButton(onPressed: () => Navigator.pop(context, 0.0), child: Text(t.t('money.remove'))),
        TextButton(onPressed: () => Navigator.pop(context), child: Text(t.t('money.cancel'))),
        TextButton(
          onPressed: () => Navigator.pop(context, _parseBudget(controller.text)),
          child: Text(t.t('money.save')),
        ),
      ],
    ),
  ).whenComplete(controller.dispose);
}

double _parseBudget(String text) {
  if (text.trim().isEmpty) return 0;
  return evaluateLine('monto ${text.trim()}') ?? 0;
}

/// Shows the budget alerts reached this month that were not shown yet.
void checkBudgetAlerts(BuildContext context) {
  final store = context.read<AppStore>();
  if (store.monthlyBudget == null && store.categoryBudgets.isEmpty) return;
  final now = DateTime.now();
  final items = collectExpenses(
    store.notes,
    {for (final l in store.links) l.id: l},
    overrides: store.categoryOverrides,
  );
  final summary = summarizeMonth(
    items,
    year: now.year,
    month: now.month,
    currency: store.effectiveCurrency,
    budget: store.monthlyBudget,
    categoryBudgets: store.categoryBudgets,
  );
  final alerts = budgetAlerts(summary, store.language)..sort((a, b) => b.level.compareTo(a.level));
  for (final alert in alerts) {
    // A 100 % alert also covers the 80 % one for the same scope.
    if (alert.level == 100) store.shownBudgetAlerts.add(alert.key.replaceFirst(RegExp(r':100$'), ':80'));
    if (!store.markBudgetAlert(alert.key)) continue;
    final t = store.strings;
    final message = t.t(alert.level >= 100 ? 'money.alert100' : 'money.alert80', {
      'name': alert.scopeName,
      'spent': formatCurrency(alert.spent, null, store.showCents),
      'budget': formatCurrency(alert.budget, null, store.showCents),
    });
    HapticFeedback.mediumImpact();
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 5)),
    );
    break;
  }
}
