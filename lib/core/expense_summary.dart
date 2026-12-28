import 'amount_text.dart';
import 'calc_settings.dart';
import 'categories.dart';
import 'currency.dart';
import 'evaluator.dart';
import 'line_dates.dart';
import 'models.dart';
import 'note_calc.dart';

/// One expense or income read from a note line. Nothing here is stored:
/// it is rebuilt from the notes' text whenever it is needed.
class ExpenseItem {
  final String noteId;
  final String noteName;
  final String lineId;
  final String text;
  final double amount;
  final String currency;
  final DateTime date;
  final bool dateFromText;
  final ExpenseCategory category;
  final bool income;

  const ExpenseItem({
    required this.noteId,
    required this.noteName,
    required this.lineId,
    required this.text,
    required this.amount,
    required this.currency,
    required this.date,
    required this.dateFromText,
    required this.category,
    required this.income,
  });
}

DateTime _dayOf(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return DateTime(d.year, d.month, d.day);
}

/// Date of a line: the one written in it, else when it was written, else
/// when the note was created.
({DateTime date, bool fromText}) lineDateOf(NoteLine line, Note note, {DateTime? now}) {
  if (line.isText) {
    final written = findLineDate(stripHashTags(line.text), now: now);
    if (written != null) return (date: written.date, fromText: true);
  }
  return (date: _dayOf(line.createdAt ?? note.createdAt), fromText: false);
}

/// Every expense/income line in [notes]. Totals, aggregates, what-if lines,
/// comments and headers are left out so nothing is counted twice.
List<ExpenseItem> collectExpenses(
  List<Note> notes,
  Map<String, SavedLink> linksById, {
  Map<String, String> overrides = const {},
  DateTime? now,
}) {
  final items = <ExpenseItem>[];
  for (final note in notes) {
    final calc = computeNote(note, linksById);
    for (var i = 1; i < note.lines.length; i++) {
      final value = calc.values[i];
      if (value == null || value == 0) continue;
      if (calc.isTotal[i] || calc.isWhatIf[i]) continue;
      final line = note.lines[i];
      final income = calc.isIncome[i];
      if (line.isText) {
        // "Sueldo 1200 − Total" or "Presupuesto 500" describe the balance,
        // not money spent.
        if (RegExp(r'\btotal\b', caseSensitive: false).hasMatch(line.text)) continue;
        if (!income && isBudgetReference(line.text)) continue;
      }
      String text;
      ExpenseCategory category;
      if (line.kind == LineKind.link) {
        final link = linksById[line.linkId];
        text = link?.title ?? '';
        category = categorize(text, overrides: overrides);
        if (category.id == 'other') category = categoryById('shopping');
      } else {
        text = line.text;
        // A line that subtracts (e.g. "- reembolso 20") lowers spending.
        category = categorize(text, income: income, overrides: overrides);
      }
      final date = lineDateOf(line, note, now: now);
      items.add(ExpenseItem(
        noteId: note.id,
        noteName: note.name,
        lineId: line.id,
        text: text,
        amount: value,
        currency: calc.currencies[i] ?? CalcSettings.defaultCurrency,
        date: date.date,
        dateFromText: date.fromText,
        category: category,
        income: income,
      ));
    }
  }
  return items;
}

class CategoryTotal {
  final ExpenseCategory category;
  final double amount;
  final int count;
  final double? budget;

  /// This month and the previous one over the same days (see
  /// [summarizeMonth]), so a month that is not over is compared fairly.
  final double comparable;
  final double previous;
  const CategoryTotal(this.category, this.amount, this.count, this.budget, {this.comparable = 0, this.previous = 0});

  /// Change against the previous month, as a fraction (0.12 = +12 %).
  double? get changeVsPrevious => previous <= 0 ? null : (comparable - previous) / previous;

  double? get budgetRatio => budget == null || budget == 0 ? null : amount / budget!;
}

class MonthSummary {
  final int year;
  final int month;
  final String currency;
  final double spent;
  final double income;
  final double previousSpent;

  /// Spending of both months over the compared days.
  final double comparableSpent;
  final double comparablePrevious;
  final List<CategoryTotal> categories;
  final List<ExpenseItem> items;
  final int otherCurrencyCount;
  final double? budget;

  const MonthSummary({
    required this.year,
    required this.month,
    required this.currency,
    required this.spent,
    required this.income,
    required this.previousSpent,
    required this.comparableSpent,
    required this.comparablePrevious,
    required this.categories,
    required this.items,
    required this.otherCurrencyCount,
    required this.budget,
  });

  double get balance => _r(income - spent);
  double? get budgetRatio => budget == null || budget == 0 ? null : spent / budget!;

  /// Change against the previous month, as a fraction (0.12 = +12 %).
  double? get changeVsPrevious =>
      comparablePrevious <= 0 ? null : (comparableSpent - comparablePrevious) / comparablePrevious;

  /// The category whose spending changed the most in money, if any changed by
  /// at least 5 %.
  CategoryTotal? get biggestChange {
    CategoryTotal? best;
    for (final c in categories) {
      final change = c.changeVsPrevious;
      if (change == null || change.abs() < 0.05) continue;
      if (best == null || (c.comparable - c.previous).abs() > (best.comparable - best.previous).abs()) best = c;
    }
    return best;
  }
}

double _r(double v) => (v * 100).round() / 100;

bool _inMonth(DateTime d, int year, int month) => d.year == year && d.month == month;

/// Totals of a month. With [throughDay], the comparison with the previous
/// month only looks at days 1 to [throughDay] of both: on the 10th, ten days
/// of spending are not measured against a whole month.
MonthSummary summarizeMonth(
  List<ExpenseItem> all, {
  required int year,
  required int month,
  String? currency,
  double? budget,
  Map<String, double> categoryBudgets = const {},
  int? throughDay,
}) {
  bool compared(DateTime d) => throughDay == null || d.day <= throughDay;
  final code = (currency ?? CalcSettings.defaultCurrency).toUpperCase();
  final prev = month == 1 ? (year: year - 1, month: 12) : (year: year, month: month - 1);
  var spent = 0.0;
  var income = 0.0;
  var previous = 0.0;
  var comparableSpent = 0.0;
  var comparablePrevious = 0.0;
  final comparableBy = <String, double>{};
  final previousBy = <String, double>{};
  var otherCurrency = 0;
  final byCategory = <String, ({ExpenseCategory category, double amount, int count})>{};
  final items = <ExpenseItem>[];
  for (final item in all) {
    final inThis = _inMonth(item.date, year, month);
    final inPrev = _inMonth(item.date, prev.year, prev.month);
    if (!inThis && !inPrev) continue;
    if (item.currency.toUpperCase() != code) {
      if (inThis) otherCurrency++;
      continue;
    }
    if (inPrev) {
      if (item.income) continue;
      previous += item.amount;
      if (compared(item.date)) {
        comparablePrevious += item.amount;
        previousBy.update(item.category.id, (v) => v + item.amount, ifAbsent: () => item.amount);
      }
      continue;
    }
    items.add(item);
    if (item.income) {
      income += item.amount;
      continue;
    }
    spent += item.amount;
    final key = item.category.id;
    if (compared(item.date)) {
      comparableSpent += item.amount;
      comparableBy.update(key, (v) => v + item.amount, ifAbsent: () => item.amount);
    }
    final current = byCategory[key];
    byCategory[key] = (
      category: item.category,
      amount: (current?.amount ?? 0) + item.amount,
      count: (current?.count ?? 0) + 1,
    );
  }
  final categories = byCategory.values
      .map((c) => CategoryTotal(
            c.category,
            _r(c.amount),
            c.count,
            categoryBudgets[c.category.id],
            comparable: _r(comparableBy[c.category.id] ?? 0),
            previous: _r(previousBy[c.category.id] ?? 0),
          ))
      .toList()
    ..sort((a, b) => b.amount.compareTo(a.amount));
  // Categories with a budget but no spending yet still show up.
  for (final entry in categoryBudgets.entries) {
    if (!byCategory.containsKey(entry.key)) {
      categories.add(CategoryTotal(categoryById(entry.key), 0, 0, entry.value));
    }
  }
  items.sort((a, b) => b.date.compareTo(a.date));
  return MonthSummary(
    year: year,
    month: month,
    currency: code,
    spent: _r(spent),
    income: _r(income),
    previousSpent: _r(previous),
    comparableSpent: _r(comparableSpent),
    comparablePrevious: _r(comparablePrevious),
    categories: categories,
    items: items,
    otherCurrencyCount: otherCurrency,
    budget: budget,
  );
}

class BudgetAlert {
  /// Unique per month, scope and level, e.g. `2026-12:food:100`.
  final String key;
  final String scopeName;
  final int level; // 80 or 100
  final double spent;
  final double budget;
  const BudgetAlert(this.key, this.scopeName, this.level, this.spent, this.budget);
}

/// Budgets that passed 80 % or 100 % this month.
List<BudgetAlert> budgetAlerts(MonthSummary summary, String language) {
  final alerts = <BudgetAlert>[];
  final ym = '${summary.year}-${summary.month.toString().padLeft(2, '0')}';
  void check(String scope, String name, double spent, double? budget) {
    if (budget == null || budget <= 0) return;
    final ratio = spent / budget;
    final level = ratio >= 1 ? 100 : ratio >= 0.8 ? 80 : 0;
    if (level == 0) return;
    alerts.add(BudgetAlert('$ym:$scope:$level', name, level, spent, budget));
  }

  check('all', language == 'es' ? 'Presupuesto del mes' : 'Monthly budget', summary.spent, summary.budget);
  for (final c in summary.categories) {
    check(c.category.id, c.category.name(language), c.amount, c.budget);
  }
  return alerts;
}

String _csvCell(String value) {
  if (value.contains(RegExp(r'[",\n;]'))) return '"${value.replaceAll('"', '""')}"';
  return value;
}

/// CSV of the expenses (comma separated, UTF-8 with BOM so Excel shows
/// accents), newest first.
String expensesToCsv(List<ExpenseItem> items, String language) {
  final es = language == 'es';
  final header = es
      ? ['Fecha', 'Tipo', 'Categoría', 'Descripción', 'Monto', 'Moneda', 'Nota']
      : ['Date', 'Type', 'Category', 'Description', 'Amount', 'Currency', 'Note'];
  final rows = <String>[header.join(',')];
  final sorted = [...items]..sort((a, b) => b.date.compareTo(a.date));
  for (final item in sorted) {
    final d = item.date;
    final date = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final type = item.income ? (es ? 'Ingreso' : 'Income') : (es ? 'Gasto' : 'Expense');
    rows.add([
      date,
      type,
      item.category.name(language),
      stripHashTags(item.text).trim(),
      formatAmountForLine(item.amount),
      item.currency,
      item.noteName,
    ].map(_csvCell).join(','));
  }
  return '\uFEFF${rows.join('\r\n')}\r\n';
}

/// Splits "almuerzo 12 y taxi 8" or "pan 2, leche 3" into one line per
/// expense when every part has its own label and amount. Returns null when
/// the line is a single expense (or an expression like "40 + 35").
List<String>? splitExpenseLine(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty || isCommentLine(trimmed) || isTotalLine(trimmed) || isWhatIfLine(trimmed)) return null;
  if (RegExp(r'\btotal\b', caseSensitive: false).hasMatch(trimmed)) return null;
  // Separators: " y ", " and ", ", ", "; " — only right after an amount.
  final parts = trimmed
      .split(RegExp(r'(?<=\d)\s*(?:,|;)\s+|(?<=\d)\s+(?:y|and)\s+(?=[A-Za-z\u00c0-\u024f])', caseSensitive: false))
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.length < 2) return null;
  final letter = RegExp(r'[A-Za-z\u00c0-\u024f]{2,}');
  for (final part in parts) {
    if (!letter.hasMatch(normalizeFreeText(part))) return null;
    if (evaluateLine(part) == null) return null;
  }
  // The first part keeps a leading "+", a date or a #tag that applies to all.
  final tag = hashTagOf(trimmed);
  final plus = trimmed.startsWith('+');
  return [
    for (var i = 0; i < parts.length; i++)
      [
        if (plus && i > 0 && !parts[i].startsWith('+')) '+',
        parts[i],
        if (tag != null && !parts[i].contains('#$tag')) '#$tag',
      ].join(' ').replaceAll('+ ', '+').trim(),
  ];
}

/// Text for a subscription line added to a note ("Netflix 15").
String subscriptionLineText(CalendarEntry entry) {
  final label = entry.label.trim().isEmpty ? 'Suscripción' : entry.label.trim();
  final amount = formatAmountForLine(entry.amount);
  return entry.kind == 'income' ? '+$label $amount' : '$label $amount';
}

/// Monthly subscriptions due in [year]/[month] (an entry repeats monthly
/// from its start date on).
List<CalendarEntry> subscriptionsForMonth(List<CalendarEntry> entries, int year, int month) {
  final out = <CalendarEntry>[];
  for (final e in entries) {
    final start = DateTime.tryParse(e.date);
    if (start == null) continue;
    if (e.recurrence == 'monthly') {
      final startMonth = DateTime(start.year, start.month);
      if (!DateTime(year, month).isBefore(startMonth)) out.add(e);
    }
  }
  return out;
}

String monthName(int month, String language) {
  const es = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];
  const en = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
  final name = (language == 'es' ? es : en)[(month - 1).clamp(0, 11)];
  return name[0].toUpperCase() + name.substring(1);
}

/// Currency [code] for display of a summary.
String summaryCurrency() => userCurrency.code;
