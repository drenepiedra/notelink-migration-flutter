import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/expense_summary.dart';
import '../core/evaluator.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../core/time_utils.dart';
import '../services/save_file.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/desktop_page.dart';
import '../widgets/expense_sheets.dart';
import 'learned_categories_screen.dart';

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
    await deliverFile(bytes, name: name, mimeType: 'text/csv');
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
    final now = DateTime.now();
    final isCurrent = _year == now.year && _month == now.month;
    // Until its last day, this month is compared over the same days.
    final partial = isCurrent && now.day < DateTime(now.year, now.month + 1, 0).day;
    final summary = summarizeMonth(
      all,
      year: _year,
      month: _month,
      currency: store.effectiveCurrency,
      budget: store.monthlyBudget,
      categoryBudgets: store.categoryBudgets,
      throughDay: partial ? now.day : null,
    );
    String money(double v) => formatCurrency(v, summary.currency, store.showCents);
    final prevMonth = _month == 1 ? 12 : _month - 1;
    final change = summary.changeVsPrevious;
    final biggest = summary.biggestChange;
    // Month names go in lower case inside a Spanish sentence.
    final prevName = store.language == 'es'
        ? monthName(prevMonth, 'es').toLowerCase()
        : monthName(prevMonth, store.language);
    String signed(double change) => '${change >= 0 ? '+' : '−'}${(change.abs() * 100).round()} %';

    final dark = AppTheme.of(context).dark;
    TextStyle label() => TextStyle(fontFamily: 'Manrope', fontSize: 12, color: colors.textSecondary);
    TextStyle mono(Color c, {double size = 14, FontWeight weight = FontWeight.w400}) =>
        TextStyle(fontFamily: 'JetBrainsMono', fontWeight: weight, fontSize: size, color: c);
    final hairline = BorderSide(color: colors.divider, width: 1);

    Widget sectionTitle(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 6),
          child: Text(
            text.toUpperCase(),
            style: TextStyle(
              fontFamily: 'Manrope',
              fontWeight: FontWeight.w700,
              fontSize: 11.5,
              letterSpacing: 0.8,
              color: colors.textSecondary,
            ),
          ),
        );

    Widget line({required Widget child, VoidCallback? onTap, bool first = false}) => InkWell(
          onTap: onTap,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(border: first ? null : Border(top: hairline)),
            child: child,
          ),
        );

    Widget bar(double ratio, Color color, {double height = 3}) => ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: LinearProgressIndicator(
            value: ratio.clamp(0, 1).toDouble(),
            minHeight: height,
            backgroundColor: colors.keyBar,
            color: color,
          ),
        );

    Color budgetColor(double ratio) => ratio >= 1
        ? colors.danger
        : ratio >= 0.8
            ? const Color(0xFFDF8E1D)
            : colors.accent;

    final maxCategory = summary.categories.isEmpty
        ? 0.0
        : summary.categories.map((c) => c.amount).reduce((a, b) => a > b ? a : b);
    final categoryTotal = summary.categories.fold<double>(0, (sum, c) => sum + c.amount);

    // Month picker: previous, current and (when not in the future) next month.
    final months = <(int, int)>[
      _month == 1 ? (_year - 1, 12) : (_year, _month - 1),
      (_year, _month),
      if (!isCurrent) _month == 12 ? (_year + 1, 1) : (_year, _month + 1),
    ];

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
          t.t('money.summary'),
          style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 16, color: colors.text),
        ),
        centerTitle: true,
        actions: [
          PopupMenuButton<String>(
            icon: Icon(Icons.more_horiz, color: colors.textSecondary),
            onSelected: (value) {
              final stamp = '$_year-${_month.toString().padLeft(2, '0')}';
              switch (value) {
                case 'csvMonth':
                  _shareCsv(store, summary.items, 'notelink-$stamp.csv');
                case 'csvAll':
                  _shareCsv(store, all, 'notelink-gastos.csv');
                case 'subs':
                  _addSubscriptions(store);
                case 'learned':
                  Navigator.of(context).push(appRoute<void>(const LearnedCategoriesScreen()));
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(value: 'csvMonth', child: Text('${t.t('money.exportCsv')} · ${t.t('money.exportMonth')}')),
              PopupMenuItem(value: 'csvAll', child: Text('${t.t('money.exportCsv')} · ${t.t('money.exportAll')}')),
              PopupMenuItem(value: 'subs', child: Text(t.t('money.addSubscriptions'))),
              PopupMenuItem(value: 'learned', child: Text(t.t('money.learned'))),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.only(bottom: 24 + MediaQuery.paddingOf(context).bottom),
        children: [
          // Segmented month control.
          Container(
            margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            height: 36,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(color: colors.keyBar, borderRadius: BorderRadius.circular(10)),
            child: Row(
              children: [
                for (final (i, (y, m)) in months.indexed)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: i == 1 ? null : () => _shift(i == 0 ? -1 : 1),
                      child: Container(
                        alignment: Alignment.center,
                        decoration: i == 1
                            ? BoxDecoration(
                                color: colors.bg,
                                borderRadius: BorderRadius.circular(8),
                                boxShadow: [
                                  BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.3 : 0.07), blurRadius: 3, offset: const Offset(0, 1)),
                                ],
                              )
                            : null,
                        child: Text(
                          i == 1 ? '${monthName(m, store.language)} $y' : monthName(m, store.language),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontWeight: i == 1 ? FontWeight.w700 : FontWeight.w500,
                            fontSize: 13,
                            color: i == 1 ? colors.text : colors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          // Hero: what was spent this month.
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${t.t('money.spent')} · ${monthName(_month, store.language)}'.toUpperCase(),
                  style: mono(colors.textSecondary, size: 11.5).copyWith(letterSpacing: 0.6),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(money(summary.spent), style: mono(colors.accent, size: 38, weight: FontWeight.w700)),
                ),
                const SizedBox(height: 2),
                Text(
                  change == null
                      ? t.t(summary.previousSpent > 0 ? 'money.noPreviousYet' : 'money.noPrevious', {'month': prevName})
                      : t.t(partial ? 'money.vsPreviousSameDays' : 'money.vsPrevious', {
                          'pct': signed(change),
                          'month': prevName,
                        }),
                  style: label(),
                ),
                if (biggest != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    t.t(biggest.changeVsPrevious! > 0 ? 'money.spentMoreOn' : 'money.spentLessOn', {
                      'pct': '${(biggest.changeVsPrevious!.abs() * 100).round()} %',
                      'category': biggest.category.name(store.language).toLowerCase(),
                      'month': prevName,
                    }),
                    style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 14, color: colors.text),
                  ),
                ],
                if (categoryTotal > 0) ...[
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: SizedBox(
                      height: 8,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (i, c) in summary.categories.indexed) ...[
                            if (i > 0) const SizedBox(width: 2),
                            Expanded(
                              flex: (c.amount / categoryTotal * 1000).round().clamp(8, 1000),
                              child: ColoredBox(color: categoryColor(c.category.id, dark)),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(height: 1, color: colors.divider),
          // Income, balance and budget as quiet rows.
          if (summary.income != 0) ...[
            line(
              first: true,
              child: SizedBox(
                height: 44,
                child: Row(children: [
                  Expanded(child: Text(t.t('money.income'), style: mono(colors.textSecondary))),
                  Text(money(summary.income), style: mono(colors.income)),
                ]),
              ),
            ),
            line(
              child: SizedBox(
                height: 44,
                child: Row(children: [
                  Expanded(child: Text(t.t('money.balance'), style: mono(colors.textSecondary))),
                  Text(money(summary.balance), style: mono(summary.balance < 0 ? colors.danger : colors.text)),
                ]),
              ),
            ),
          ],
          line(
            first: summary.income == 0,
            onTap: () async {
              final value = await showBudgetDialog(context, title: t.t('money.budget'), current: store.monthlyBudget);
              if (value != null) store.setMonthlyBudget(value);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(child: Text(t.t('money.budget'), style: mono(colors.textSecondary))),
                    Flexible(
                      child: Text(
                        summary.budget == null
                            ? '${t.t('money.budgetSet')} →'
                            : t.t('money.budgetUsed', {'used': money(summary.spent), 'budget': money(summary.budget!)}),
                        textAlign: TextAlign.right,
                        style: mono(colors.accent, size: 13),
                      ),
                    ),
                  ]),
                  if (summary.budgetRatio != null) ...[
                    const SizedBox(height: 8),
                    bar(summary.budgetRatio!, budgetColor(summary.budgetRatio!), height: 6),
                    const SizedBox(height: 6),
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
          ),
          Container(height: 1, color: colors.divider, margin: const EdgeInsets.symmetric(horizontal: 20)),
          if (summary.items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
              child: Text(t.t('money.empty'), textAlign: TextAlign.center, style: label()),
            ),
          if (summary.categories.isNotEmpty) ...[
            sectionTitle(t.t('money.byCategory')),
            for (final (i, c) in summary.categories.indexed)
              line(
                first: i == 0,
                onTap: () async {
                  final value = await showBudgetDialog(
                    context,
                    title: t.t('money.budgetFor', {'name': c.category.name(store.language)}),
                    current: c.budget,
                  );
                  if (value != null) store.setCategoryBudget(c.category.id, value);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: categoryColor(c.category.id, dark),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              c.category.name(store.language),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: mono(colors.text),
                            ),
                          ),
                          if (categoryTotal > 0)
                            Padding(
                              padding: const EdgeInsets.only(right: 12),
                              child: Text(
                                '${(c.amount / categoryTotal * 100).round()}%',
                                style: mono(colors.textSecondary, size: 12),
                              ),
                            ),
                          Text(money(c.amount), style: mono(colors.accent)),
                        ],
                      ),
                      const SizedBox(height: 7),
                      Padding(
                        padding: const EdgeInsets.only(left: 19),
                        child: c.budgetRatio != null
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  bar(c.budgetRatio!, budgetColor(c.budgetRatio!)),
                                  const SizedBox(height: 4),
                                  Text(
                                    t.t('money.budgetUsed', {'used': money(c.amount), 'budget': money(c.budget!)}),
                                    style: label(),
                                  ),
                                ],
                              )
                            : bar(maxCategory == 0 ? 0 : c.amount / maxCategory, categoryColor(c.category.id, dark)),
                      ),
                      if (c.changeVsPrevious != null && c.changeVsPrevious!.abs() >= 0.005)
                        Padding(
                          padding: const EdgeInsets.only(left: 19, top: 4),
                          child: Text(
                            t.t('money.vsPrevious', {'pct': signed(c.changeVsPrevious!), 'month': prevName}),
                            style: label(),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
          if (summary.otherCurrencyCount > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: Text(t.t('money.otherCurrencies', {'count': '${summary.otherCurrencyCount}'}), style: label()),
            ),
          if (summary.items.isNotEmpty) ...[
            sectionTitle(t.t('money.movements')),
            for (final (i, item) in summary.items.take(200).indexed)
              line(
                first: i == 0,
                onTap: () {
                  store.selectTab(item.noteId);
                  Navigator.popUntil(context, (route) => route.isFirst);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.text.trim(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: mono(colors.text),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${item.noteName} · ${dateLabel(item.date.millisecondsSinceEpoch, store.language)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: mono(colors.textSecondary, size: 11.5),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      if (item.income)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(color: incomeBadge(colors, dark), borderRadius: BorderRadius.circular(6)),
                          child: Text('+${money(item.amount)}', style: mono(incomeBadgeText(colors, dark), weight: FontWeight.w700)),
                        )
                      else
                        Text(money(item.amount), style: mono(colors.accent)),
                    ],
                  ),
                ),
              ),
          ],
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: PrimaryButton(
              label: t.t('money.exportCsv'),
              icon: Icons.table_view_outlined,
              secondary: true,
              onPressed: () {
                HapticFeedback.selectionClick();
                final stamp = '$_year-${_month.toString().padLeft(2, '0')}';
                _shareCsv(store, summary.items, 'notelink-$stamp.csv');
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// A calm, fixed color per category, used by the summary bars.
Color categoryColor(String id, bool dark) {
  const light = {
    'food': Color(0xFFDF8E1D),
    'groceries': Color(0xFF40A02B),
    'transport': Color(0xFF1E66F5),
    'home': Color(0xFF7287FD),
    'health': Color(0xFFE64553),
    'fun': Color(0xFFD20F39),
    'shopping': Color(0xFFEA76CB),
    'education': Color(0xFF04A5E5),
    'debt': Color(0xFFFE640B),
    'pets': Color(0xFFDD7878),
    'income': Color(0xFF40A02B),
    'other': Color(0xFF9CA0B0),
  };
  const night = {
    'food': Color(0xFFF9E2AF),
    'groceries': Color(0xFFA6E3A1),
    'transport': Color(0xFF89B4FA),
    'home': Color(0xFFB4BEFE),
    'health': Color(0xFFEBA0AC),
    'fun': Color(0xFFF38BA8),
    'shopping': Color(0xFFF5C2E7),
    'education': Color(0xFF89DCEB),
    'debt': Color(0xFFFAB387),
    'pets': Color(0xFFF2CDCD),
    'income': Color(0xFFA6E3A1),
    'other': Color(0xFF7F849C),
  };
  final table = dark ? night : light;
  final known = table[id];
  if (known != null) return known;
  // Custom #tags get a stable color from the same family.
  final values = table.values.toList();
  return values[id.codeUnits.fold<int>(0, (a, b) => a + b) % (values.length - 1)];
}
