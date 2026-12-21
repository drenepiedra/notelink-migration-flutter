import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/expense_summary.dart';
import '../core/evaluator.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../core/time_utils.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/expense_sheets.dart';

/// Monthly spending by category, budgets, CSV export and subscriptions.
/// Everything is computed from the notes' text; nothing extra is stored
/// except the budgets the user sets.
class SummaryScreen extends StatefulWidget {
  const SummaryScreen({super.key});

  @override
  State<SummaryScreen> createState() => _SummaryScreenState();
}

class _SummaryScreenState extends State<SummaryScreen> {
  late int _year;
  late int _month;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _year = now.year;
    _month = now.month;
  }

  void _shift(int delta) {
    setState(() {
      var m = _month + delta;
      var y = _year;
      while (m < 1) {
        m += 12;
        y--;
      }
      while (m > 12) {
        m -= 12;
        y++;
      }
      _month = m;
      _year = y;
    });
  }

  List<ExpenseItem> _items(AppStore store) => collectExpenses(
        store.notes,
        {for (final l in store.links) l.id: l},
        overrides: store.categoryOverrides,
      );

  Future<void> _shareCsv(AppStore store, List<ExpenseItem> items, String name) async {
    final t = store.strings;
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.t('money.exportEmpty'))));
      return;
    }
    final csv = expensesToCsv(items, store.language);
    final bytes = Uint8List.fromList(utf8.encode(csv));
    final file = XFile.fromData(bytes, mimeType: 'text/csv', name: name);
    await SharePlus.instance.share(
      ShareParams(files: [file], fileNameOverrides: [name], subject: name, title: name),
    );
  }

  void _addSubscriptions(AppStore store) {
    final t = store.strings;
    final subs = subscriptionsForMonth(store.calendarEntries, _year, _month);
    if (subs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.t('money.subscriptionsNone'))));
      return;
    }
    final name = t.t('money.subscriptionsNote', {'month': '${monthName(_month, store.language)} $_year'});
    final created = DateTime(_year, _month, 1).millisecondsSinceEpoch;
    final lines = <NoteLine>[
      NoteLine(id: uid('line'), kind: LineKind.text, text: name, createdAt: created),
      for (final s in subs)
        NoteLine(
          id: uid('line'),
          kind: LineKind.text,
          text: subscriptionLineText(s),
          createdAt: _dueDate(s).millisecondsSinceEpoch,
        ),
      NoteLine(id: uid('line'), kind: LineKind.text, text: t.t('keys.total')),
    ];
    store.addNote(name: name, lines: lines);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(t.t('money.subscriptionsAdded', {'count': '${subs.length}', 'note': name}))),
    );
    Navigator.pop(context);
  }

  DateTime _dueDate(CalendarEntry entry) {
    final start = DateTime.tryParse(entry.date) ?? DateTime(_year, _month, 1);
    final lastDay = DateTime(_year, _month + 1, 0).day;
    return DateTime(_year, _month, start.day > lastDay ? lastDay : start.day);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final t = store.strings;
    final colors = AppTheme.of(context).colors;
    final all = _items(store);
    final summary = summarizeMonth(
      all,
      year: _year,
      month: _month,
      currency: store.effectiveCurrency,
      budget: store.monthlyBudget,
      categoryBudgets: store.categoryBudgets,
    );
    String money(double v) => formatCurrency(v, summary.currency, store.showCents);
    final prevMonth = _month == 1 ? 12 : _month - 1;
    final change = summary.changeVsPrevious;
    final now = DateTime.now();
    final isCurrent = _year == now.year && _month == now.month;

    TextStyle label() => TextStyle(fontFamily: 'Manrope', fontSize: 12, color: colors.textSecondary);
    TextStyle amount(Color c, [double size = 18]) =>
        TextStyle(fontFamily: 'JetBrainsMono', fontWeight: FontWeight.w700, fontSize: size, color: c);

    Widget card(Widget child) => Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.border),
          ),
          child: child,
        );

    Widget progress(double ratio) => ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: ratio.clamp(0, 1).toDouble(),
            minHeight: 6,
            backgroundColor: colors.surface,
            color: ratio >= 1
                ? colors.danger
                : ratio >= 0.8
                    ? Colors.orange
                    : colors.accent,
          ),
        );

    final maxCategory = summary.categories.isEmpty
        ? 0.0
        : summary.categories.map((c) => c.amount).reduce((a, b) => a > b ? a : b);

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.chevron_left, size: 24, color: colors.text),
          tooltip: t.t('a11y.back'),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          t.t('money.summary'),
          style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w800, fontSize: 18, color: colors.text),
        ),
        centerTitle: true,
        actions: [
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert, color: colors.text),
            onSelected: (value) {
              final stamp = '$_year-${_month.toString().padLeft(2, '0')}';
              switch (value) {
                case 'csvMonth':
                  _shareCsv(store, summary.items, 'notelink-$stamp.csv');
                case 'csvAll':
                  _shareCsv(store, all, 'notelink-gastos.csv');
                case 'subs':
                  _addSubscriptions(store);
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(value: 'csvMonth', child: Text('${t.t('money.exportCsv')} · ${t.t('money.exportMonth')}')),
              PopupMenuItem(value: 'csvAll', child: Text('${t.t('money.exportCsv')} · ${t.t('money.exportAll')}')),
              PopupMenuItem(value: 'subs', child: Text(t.t('money.addSubscriptions'))),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Row(
            children: [
              IconButton(icon: Icon(Icons.chevron_left, color: colors.text), onPressed: () => _shift(-1)),
              Expanded(
                child: Text(
                  '${monthName(_month, store.language)} $_year',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w800, fontSize: 17, color: colors.text),
                ),
              ),
              IconButton(
                icon: Icon(Icons.chevron_right, color: isCurrent ? colors.border : colors.text),
                onPressed: isCurrent ? null : () => _shift(1),
              ),
            ],
          ),
          const SizedBox(height: 6),
          card(Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t.t('money.spent'), style: label()),
                      Text(money(summary.spent), style: amount(colors.totalDot, 22)),
                    ]),
                  ),
                  if (summary.income != 0)
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(t.t('money.income'), style: label()),
                      Text(money(summary.income), style: amount(colors.income, 15)),
                      const SizedBox(height: 4),
                      Text(t.t('money.balance'), style: label()),
                      Text(money(summary.balance), style: amount(summary.balance < 0 ? colors.danger : colors.accent, 15)),
                    ]),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                change == null
                    ? t.t('money.noPrevious', {'month': monthName(prevMonth, store.language)})
                    : t.t('money.vsPrevious', {
                        'pct': '${change >= 0 ? '+' : '−'}${(change.abs() * 100).round()} %',
                        'month': monthName(prevMonth, store.language),
                      }),
                style: label(),
              ),
              const SizedBox(height: 14),
              InkWell(
                onTap: () async {
                  final value = await showBudgetDialog(context, title: t.t('money.budget'), current: store.monthlyBudget);
                  if (value != null) store.setMonthlyBudget(value);
                },
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(t.t('money.budget'), style: label())),
                        Text(
                          summary.budget == null
                              ? t.t('money.budgetSet')
                              : t.t('money.budgetUsed', {'used': money(summary.spent), 'budget': money(summary.budget!)}),
                          style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 12, color: colors.accent),
                        ),
                      ],
                    ),
                    if (summary.budgetRatio != null) ...[
                      const SizedBox(height: 6),
                      progress(summary.budgetRatio!),
                      const SizedBox(height: 4),
                      Text(
                        summary.spent <= summary.budget!
                            ? t.t('money.budgetLeft', {'left': money(summary.budget! - summary.spent)})
                            : t.t('money.budgetOver', {'over': money(summary.spent - summary.budget!)}),
                        style: label(),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          )),
          if (summary.items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(t.t('money.empty'), textAlign: TextAlign.center, style: label()),
            ),
          if (summary.categories.isNotEmpty) ...[
            Padding(padding: const EdgeInsets.fromLTRB(4, 6, 4, 8), child: SectionLabel(t.t('money.byCategory'))),
            card(Column(
              children: [
                for (final c in summary.categories)
                  InkWell(
                    onTap: () async {
                      final value = await showBudgetDialog(
                        context,
                        title: t.t('money.budgetFor', {'name': c.category.name(store.language)}),
                        current: c.budget,
                      );
                      if (value != null) store.setCategoryBudget(c.category.id, value);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(c.category.emoji, style: const TextStyle(fontSize: 18)),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  c.category.name(store.language),
                                  style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 15, color: colors.text),
                                ),
                              ),
                              Text(money(c.amount), style: amount(colors.text, 14)),
                            ],
                          ),
                          const SizedBox(height: 6),
                          if (c.budgetRatio != null) ...[
                            progress(c.budgetRatio!),
                            const SizedBox(height: 3),
                            Text(t.t('money.budgetUsed', {'used': money(c.amount), 'budget': money(c.budget!)}), style: label()),
                          ] else
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: maxCategory == 0 ? 0 : (c.amount / maxCategory).clamp(0, 1).toDouble(),
                                minHeight: 4,
                                backgroundColor: colors.surface,
                                color: colors.accentSoftText,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            )),
          ],
          if (summary.otherCurrencyCount > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(t.t('money.otherCurrencies', {'count': '${summary.otherCurrencyCount}'}), style: label()),
            ),
          if (summary.items.isNotEmpty) ...[
            Padding(padding: const EdgeInsets.fromLTRB(4, 6, 4, 8), child: SectionLabel(t.t('money.movements'))),
            card(Column(
              children: [
                for (final item in summary.items.take(200))
                  InkWell(
                    onTap: () {
                      store.selectTab(item.noteId);
                      Navigator.popUntil(context, (route) => route.isFirst);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Text(item.category.emoji, style: const TextStyle(fontSize: 16)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.text.trim(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w600, fontSize: 14, color: colors.text),
                                ),
                                Text(
                                  '${dateLabel(item.date.millisecondsSinceEpoch, store.language)} · ${item.noteName}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: label(),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '${item.income ? '+' : ''}${money(item.amount)}',
                            style: amount(item.income ? colors.income : colors.text, 14),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            )),
          ],
          const SizedBox(height: 8),
          PrimaryButton(
            label: t.t('money.exportCsv'),
            icon: Icons.table_view_outlined,
            secondary: true,
            onPressed: () {
              HapticFeedback.selectionClick();
              final stamp = '$_year-${_month.toString().padLeft(2, '0')}';
              _shareCsv(store, summary.items, 'notelink-$stamp.csv');
            },
          ),
        ],
      ),
    );
  }
}
