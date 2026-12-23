import 'amounts.dart';
import 'currency.dart';
import 'evaluator.dart';
import 'goals.dart';
import '../core/models.dart';

class NoteCalc {
  final List<double?> values;
  final List<bool> isTotal;
  final List<bool> isIncome;
  final List<bool> isWhatIf;
  final List<String?> aggregateKind;
  final List<String?> currencies;
  final List<LineAnalysis?> analyses;

  /// Savings goals ("meta viaje 500"). They are a plan, not money that moved,
  /// so they have no value and never reach a total.
  final List<SavingsGoal?> goals;
  final String? currency;
  final double? spent;
  final double? income;
  final double? balance;

  const NoteCalc({
    required this.values,
    required this.isTotal,
    required this.isIncome,
    required this.isWhatIf,
    required this.aggregateKind,
    required this.currencies,
    required this.analyses,
    required this.goals,
    required this.currency,
    required this.spent,
    required this.income,
    required this.balance,
  });
}

bool isSectionHeader(String text) => RegExp(r'^\s*#\s*\S').hasMatch(text);

String sectionTitle(String text) => text.replaceFirst(RegExp(r'^\s*#+\s*'), '');

bool _isHeaderAt(List<NoteLine> lines, int index) {
  if (index <= 0) return false;
  final line = lines[index];
  return line.isText && isSectionHeader(line.text);
}

Set<String> hiddenLineIds(List<NoteLine> lines) {
  final hidden = <String>{};
  var hiding = false;
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    if (_isHeaderAt(lines, i)) {
      hiding = line.isText && line.collapsed;
      continue;
    }
    if (hiding) hidden.add(line.id);
  }
  return hidden;
}

int sectionLineCount(List<NoteLine> lines, int headerIndex) {
  var count = 0;
  for (var i = headerIndex + 1; i < lines.length; i++) {
    final line = lines[i];
    if (_isHeaderAt(lines, i)) break;
    if (line.kind == LineKind.link || line.text.trim().isNotEmpty) count++;
  }
  return count;
}

NoteCalc computeNote(Note note, Map<String, SavedLink> linksById) {
  final n = note.lines.length;
  final values = List<double?>.filled(n, null);
  final isTotal = List<bool>.filled(n, false);
  final isIncome = List<bool>.filled(n, false);
  final isWhatIf = List<bool>.filled(n, false);
  final aggregateKind = List<String?>.filled(n, null);
  final currencies = List<String?>.filled(n, null);
  final analyses = List<LineAnalysis?>.filled(n, null);
  final goals = List<SavingsGoal?>.filled(n, null);
  final totals = <double>[];
  final segmentSums = <double>[];
  final segmentCounts = <int>[];
  final totalRecords = <({int index, double base})>[];
  final aggregates = <({int index, String kind})>[];
  final ctx = EvalContext();
  var segmentSum = 0.0;
  var segmentCount = 0;
  var incomeSum = 0.0;
  var incomeCount = 0;
  String? noteCurrency;

  void registerVariable(String label, double value) {
    final key = label.trim().toLowerCase();
    if (key.isEmpty) return;
    ctx.variables[key] = value;
    final first = key.split(RegExp(r'\s+')).first;
    if (first.isNotEmpty && !ctx.variables.containsKey(first)) ctx.variables[first] = value;
  }

  double? priceOf(String linkId) => linksById[linkId]?.price;

  for (var index = 0; index < n; index++) {
    final line = note.lines[index];
    if (index == 0) continue;
    if (line.isText && isCommentLine(line.text)) continue;
    if (line.isText && isSectionHeader(line.text)) continue;
    if (line.isText) {
      final aggregate = parseAggregateKind(line.text);
      if (aggregate != null) {
        isTotal[index] = true;
        aggregateKind[index] = aggregate;
        aggregates.add((index: index, kind: aggregate));
        continue;
      }
    }
    if (line.isText && (goals[index] = parseGoal(line.text)) != null) continue;
    if (line.isText && isWhatIfLine(line.text)) {
      isWhatIf[index] = true;
      final detected = detectCurrency(line.text);
      if (detected != null) {
        currencies[index] = detected;
        noteCurrency = detected;
      }
      final analysis = analyzeLine(line.text, ctx);
      analyses[index] = analysis;
      values[index] = analysis.value;
      continue;
    }
    if (line.kind == LineKind.link) {
      final link = linksById[line.linkId];
      final price = priceOf(line.linkId ?? '');
      currencies[index] = symbolToCode(link?.currency);
      values[index] = price;
      if (price != null) {
        segmentSum += price;
        segmentCount += 1;
      }
      continue;
    }
    if (!line.isText) continue;
    if (isTotalLine(line.text)) {
      isTotal[index] = true;
      final expr = totalAmountExpr(line.text) ?? '';
      final base = expr.isNotEmpty ? (evaluateLine(expr, ctx) ?? 0.0) : 0.0;
      segmentSums.add(_round2(segmentSum));
      segmentCounts.add(segmentCount);
      totalRecords.add((index: index, base: base.toDouble()));
      final provisional = base != 0 || segmentCount > 0 ? _round2(base + segmentSum) : null;
      values[index] = provisional;
      if (provisional != null) ctx.totalValue = provisional;
      segmentSum = 0;
      segmentCount = 0;
      continue;
    }
    final detected = detectCurrency(line.text);
    if (detected != null) {
      currencies[index] = detected;
      noteCurrency = detected;
    }
    final analysis = analyzeLine(line.text, ctx);
    analyses[index] = analysis;
    final value = analysis.value;
    values[index] = value;
    if (value != null) {
      if (isIncomeLine(line.text)) {
        isIncome[index] = true;
        incomeSum += value;
        incomeCount += 1;
        final label = _labelOf(line.text.replaceFirst(RegExp(r'^\s*\+\s?'), ''), ctx.variables);
        registerVariable(label, value);
      } else {
        segmentSum += value;
        segmentCount += 1;
        final label = _labelOf(line.text, ctx.variables);
        registerVariable(label, value);
      }
    }
  }

  segmentSums.add(_round2(segmentSum));
  segmentCounts.add(segmentCount);

  for (var k = 0; k < totalRecords.length; k++) {
    final rec = totalRecords[k];
    final above = segmentSums[k];
    final below = segmentSums[k + 1];
    final countAbove = segmentCounts[k];
    final countBelow = segmentCounts[k + 1];
    final subtractsBelow = rec.index == 1;
    if (rec.base == 0 && countAbove == 0 && (!subtractsBelow || countBelow == 0)) {
      values[rec.index] = null;
      continue;
    }
    final value = _round2(rec.base + above - (subtractsBelow ? below : 0));
    values[rec.index] = value;
    totals.add(value);
  }

  final spent = totals.isNotEmpty ? totals.last : _sumExpenseValues(values, isIncome, isWhatIf);
  final income = incomeCount > 0 ? _round2(incomeSum) : null;

  double? balance;
  if (income != null) {
    balance = _round2(income - (spent ?? 0));
  } else {
    for (var i = note.lines.length - 1; i >= 1; i--) {
      final line = note.lines[i];
      if (!line.isText || values[i] == null) continue;
      if (!isBudgetReference(line.text)) continue;
      final value = values[i]!;
      balance = RegExp(r'\btotal\b', caseSensitive: false).hasMatch(line.text) || spent == null
          ? value
          : _round2(value - spent);
      break;
    }
  }

  for (final aggregate in aggregates) {
    values[aggregate.index] = aggregate.kind == 'spent'
        ? spent
        : aggregate.kind == 'income'
            ? income
            : balance;
  }

  return NoteCalc(
    values: values,
    isTotal: isTotal,
    isIncome: isIncome,
    isWhatIf: isWhatIf,
    aggregateKind: aggregateKind,
    currencies: currencies,
    analyses: analyses,
    goals: goals,
    currency: noteCurrency,
    spent: spent,
    income: income,
    balance: balance,
  );
}

double _round2(double value) => (value * 100).round() / 100;

String _escapeRegExp(String s) => s.replaceAllMapped(RegExp(r'[.*+?^${}()|\[\]\\]'), (m) => '\\${m.group(0)}');

String _labelOf(String text, Map<String, double> variables) {
  final trimmed = text.trim();
  final names = variables.keys.toList()..sort((a, b) => b.length.compareTo(a.length));
  final startsKnown = RegExp(r'^total\b', caseSensitive: false).hasMatch(trimmed) ||
      names.any((n) => RegExp('^${_escapeRegExp(n)}\\b', caseSensitive: false).hasMatch(trimmed));
  if (startsKnown) return trimmed.split(RegExp(r'\s+')).first;
  final index = _firstDigitOrParen(trimmed);
  return index == -1 ? trimmed : trimmed.substring(0, index).trim();
}

int _firstDigitOrParen(String text) {
  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if ((c.codeUnitAt(0) >= 48 && c.codeUnitAt(0) <= 57) || c == '(') return i;
  }
  return -1;
}

double? _sumExpenseValues(List<double?> values, List<bool> isIncome, List<bool> isWhatIf) {
  var sum = 0.0;
  var count = 0;
  for (var i = 0; i < values.length; i++) {
    final v = values[i];
    if (v != null && !isIncome[i] && !isWhatIf[i]) {
      sum += v;
      count += 1;
    }
  }
  return count > 0 ? _round2(sum) : null;
}

class LineDisplay {
  final String? value;
  final String kind; // money | quantity | range | goal
  const LineDisplay(this.value, this.kind);
}

LineDisplay lineDisplay(NoteCalc calc, int index, bool showCents) {
  final goal = calc.goals[index];
  if (goal != null) return LineDisplay(formatCurrency(goal.target, goal.currency, showCents), 'goal');
  final value = calc.values[index];
  if (value != null) {
    return LineDisplay(formatCurrency(value, calc.currencies[index], showCents), 'money');
  }
  final analysis = calc.analyses[index];
  if (analysis != null && analysis.kind == AmountKind.quantity && analysis.quantity != null) {
    final suffix = analysis.unit != null ? ' ${analysis.unit}' : '';
    return LineDisplay('×${formatAmount(analysis.quantity!)}$suffix', 'quantity');
  }
  if (analysis != null && analysis.kind == AmountKind.range && analysis.range != null) {
    return LineDisplay(
      '${formatAmount(analysis.range!.min)}–${formatAmount(analysis.range!.max)}',
      'range',
    );
  }
  return const LineDisplay(null, 'money');
}

double? sharePercentFor(String gave, double value, double? spent, double? income) {
  final reference = gave == 'expense' ? spent : gave == 'income' ? income : null;
  if (reference == null || reference == 0) return null;
  return (value.abs() / reference.abs()) * 100;
}
