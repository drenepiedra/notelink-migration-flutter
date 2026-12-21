import 'categories.dart';
import 'currency.dart';
import 'evaluator.dart';
import 'units.dart';

class AmountRange {
  final double min;
  final double max;
  const AmountRange(this.min, this.max);
}

enum AmountKind { money, quantity, range, none }

class LineAnalysis {
  final AmountKind kind;
  final double? value;
  final double? quantity;
  final String? unit;
  final AmountRange? range;

  const LineAnalysis({
    required this.kind,
    this.value,
    this.quantity,
    this.unit,
    this.range,
  });

  static const empty = LineAnalysis(kind: AmountKind.none);
}

double _round2(double value) => (value * 100).round() / 100;

LineAnalysis _money(double value, [double? quantity, String? unit]) =>
    LineAnalysis(kind: AmountKind.money, value: _round2(value), quantity: quantity, unit: unit);

LineAnalysis _quantity(double value, String? unit) =>
    LineAnalysis(kind: AmountKind.quantity, quantity: value, unit: unit);

LineAnalysis _range(double a, double b) => LineAnalysis(
      kind: AmountKind.range,
      range: AmountRange(a < b ? a : b, a < b ? b : a),
    );

double? _toNumber(String? raw) {
  if (raw == null) return null;
  final cleaned = raw.replaceAll(RegExp(r'[^\d.]'), '');
  if (cleaned.isEmpty) return null;
  final value = double.tryParse(cleaned);
  return value != null && value.isFinite ? value : null;
}

final RegExp _moneyCue = RegExp(
  r'\b(?:cuesta|cuestan|costó|costo|costaron|vale|valen|precio|price|cost|pagué|pague|gasté|gaste)\b',
  caseSensitive: false,
);

final List<RegExp> _rangePatterns = [
  RegExp(r'\bentre\s+([$€£]?\s*[\d.,]+)\s+(?:y|and|a)\s+([$€£]?\s*[\d.,]+)', caseSensitive: false),
  RegExp(r'\bde\s+([$€£]?\s*[\d.,]+)\s+(?:a|hasta|to)\s+([$€£]?\s*[\d.,]+)', caseSensitive: false),
  RegExp(r'^\s*([$€£]?\s*[\d.,]+)\s*[-–—]\s*([$€£]?\s*[\d.,]+)\s*$'),
  RegExp(r'^\s*([$€£]?\s*[\d.,]+)\s+(?:a|o|hasta|to)\s+([$€£]?\s*[\d.,]+)\s*$', caseSensitive: false),
];

final RegExp _genericProductRe = RegExp(
  r'^\s*(\d[\d.,]*)\s+.+?\s+(?:a|at|@|cada|c/u|por|×|x|\*)\s+(.+)$',
  caseSensitive: false,
);

final RegExp _leadingNumberRe = RegExp(r'^\s*(\d[\d.,]*)\s+(\S.*)$');

final RegExp _leadingQtyWithTotalRe = RegExp(
  r'^\s*(\d[\d.,]*)\s+[^\d+\-*/×x]+?\s+([$€£]?\s*\d[\d.,]*(?:\s*[+\-*/]\s*[\d.,]+)*)\s*$',
);

double? _firstNumber(String text) {
  final match = RegExp(r'[\d][\d.,]*').firstMatch(text);
  return match == null ? null : _toNumber(match.group(0));
}

double? _leadingNumber(String text) {
  final match = RegExp(r'^\s*(\d[\d.,]*)').firstMatch(text);
  return match == null ? null : _toNumber(match.group(1));
}

LineAnalysis analyzeLine(String text, EvalContext ctx) {
  final trimmed = normalizeFreeText(text);
  if (trimmed.isEmpty) return LineAnalysis.empty;

  for (final pattern in _rangePatterns) {
    final match = pattern.firstMatch(trimmed);
    if (match != null) {
      final a = _toNumber(match.group(1));
      final b = _toNumber(match.group(2));
      if (a != null && b != null) return _range(a, b);
    }
  }

  final hasCurrency = detectCurrency(trimmed) != null;
  final body = hasCurrency ? stripCurrencyTokens(trimmed) : trimmed;
  final unit = detectUnit(body);

  if (hasCurrency || _moneyCue.hasMatch(trimmed)) {
    final value = evaluateLine(trimmed, ctx);
    if (value != null) return _money(value, _leadingNumber(trimmed), detectUnit(trimmed));
  }

  if (unit != null) {
    final value = evaluateLine(body, ctx);
    if (value != null) {
      final qty = _leadingNumber(body) ?? _firstNumber(body);
      return _money(value, qty, unit);
    }
    final qty = _firstNumber(body);
    if (qty != null) return _quantity(qty, unit);
    return LineAnalysis.empty;
  }

  final product = _genericProductRe.firstMatch(body);
  if (product != null) {
    final qty = _toNumber(product.group(1));
    final price = evaluateLine(product.group(2)!, ctx);
    if (qty != null && price != null) return _money(qty * price, qty, null);
  }

  final withTotal = _leadingQtyWithTotalRe.firstMatch(body);
  if (withTotal != null) {
    final qty = _toNumber(withTotal.group(1));
    final value = evaluateLine(withTotal.group(2)!, ctx);
    if (qty != null && value != null) return _money(value, qty, null);
  }

  final lead = _quantityFromLeadingNumber(body);
  if (lead != null) return _quantity(lead.quantity, lead.unit);

  final value = evaluateLine(body, ctx);
  if (value != null) return _money(value);
  return LineAnalysis.empty;
}

({double quantity, String? unit})? _quantityFromLeadingNumber(String text) {
  final match = _leadingNumberRe.firstMatch(text);
  if (match == null) return null;
  final rest = match.group(2)!;
  if (RegExp(r'^(?:de|of)\b', caseSensitive: false).hasMatch(rest)) return null;
  if (RegExp(r'[+\-*/×]').hasMatch(rest) || RegExp(r'\d').hasMatch(rest)) return null;
  // "25 taxi", "40 gasolina": a known expense word makes it money.
  if (hasExpenseKeyword(rest) && detectUnit(text) == null) return null;
  final quantity = _toNumber(match.group(1));
  if (quantity == null) return null;
  return (quantity: quantity, unit: detectUnit(text));
}
