import 'calc_settings.dart';
import 'categories.dart';
import 'currency.dart';
import 'line_dates.dart';
import 'text_numbers.dart';
import 'units.dart';

/// Pure calculation engine ported from the React Native app.
/// Supports numbers, + − × ÷ x * /, parentheses, percentages, thousands
/// separators, magnitude shorthands, the "Total" keyword and variables.

class EvalContext {
  double? totalValue;
  final Map<String, double> variables;

  EvalContext({this.totalValue, Map<String, double>? variables})
      : variables = variables ?? <String, double>{};
}

final EvalContext emptyContext = EvalContext();

const String minusSign = '−';

bool isTotalLine(String text) => totalAmountExpr(text) != null;

String? totalAmountExpr(String text) {
  final m = RegExp(r'^\s*total\b(.*)$', caseSensitive: false).firstMatch(text);
  if (m == null) return null;
  final rest = m.group(1)!.trim();
  if (rest.isEmpty) return '';
  if (!RegExp(r'\d').hasMatch(rest)) return null;
  final stripped = _stripMagnitudeSuffixes(stripCurrencyTokens(rest));
  if (RegExp(r'[a-z]', caseSensitive: false).hasMatch(stripped)) return null;
  return rest;
}

bool isCommentLine(String text) => RegExp(r'^\s*\/\/').hasMatch(text);

/// Income: a line that starts with `+`, or one that names an income word
/// ("sueldo 2000", "me pagaron 500", "venta bici 80"). Lines that start
/// with `-` or refer to `Total` ("Sueldo 1200 − Total") stay as they are.
bool isIncomeLine(String text) {
  if (RegExp(r'^\s*\+').hasMatch(text)) return true;
  if (RegExp(r'^\s*[-−–—?]').hasMatch(text)) return false;
  if (isCommentLine(text)) return false;
  if (RegExp(r'\btotal\b', caseSensitive: false).hasMatch(text)) return false;
  if (!RegExp(r'\d').hasMatch(normalizeNumberText(text))) return false;
  return hasIncomeKeyword(text);
}

final RegExp _periodPhraseRe = RegExp(
  r'\s*(?:\b(?:x|por|al|a\s+la|cada|per|a|each)\s*|/\s*)(?:mes|semana|d[ií]a|a[ñn]o|quincena|month|week|day|year)\b',
  caseSensitive: false,
);
final RegExp _periodWordRe = RegExp(
  r'\b(?:mensual(?:es)?|semanal(?:es)?|diari[oa]s?|anual(?:es)?|quincenal(?:es)?|monthly|weekly|daily|yearly)\b',
  caseSensitive: false,
);

/// Turns freely written text into what the calculator reads: localized
/// numbers and number words become digits, `#tags` and "x mes" / "mensual"
/// are dropped, and words that join amounts ("y", "más", "entre") become
/// operators.
String normalizeFreeText(String text) {
  var s = stripHashTags(text);
  s = normalizeNumberText(s);
  s = stripLineDate(s);
  s = s.replaceAll(_periodPhraseRe, ' ').replaceAll(_periodWordRe, ' ');
  return s.replaceAll(RegExp(r'[ \t]+'), ' ').trim();
}

String? parseAggregateKind(String text) {
  final m = RegExp(r'^\s*total\s+([a-z]+)\s*$', caseSensitive: false).firstMatch(text);
  if (m == null) return null;
  switch (m.group(1)!.toLowerCase()) {
    case 'gasto':
    case 'gastos':
    case 'spent':
    case 'expense':
    case 'expenses':
      return 'spent';
    case 'ingreso':
    case 'ingresos':
    case 'income':
      return 'income';
    case 'balance':
      return 'balance';
  }
  return null;
}

bool isWhatIfLine(String text) => RegExp(r'^\s*\?').hasMatch(text);

String stripWhatIfMarker(String text) => text.replaceFirst(RegExp(r'^\s*\?\s?'), '');

const List<String> _budgetWords = ['budget', 'salary', 'presupuesto', 'sueldo'];

bool isBudgetReference(String text) {
  final lower = text.trim().toLowerCase();
  return _budgetWords.any(lower.contains);
}

String _normalizeOperators(String s) {
  return _wordOperators(s
      .replaceAll(RegExp('[×✕]'), '*')
      .replaceAll('÷', '/')
      .replaceAll(RegExp('[−–—]'), '-')
      .replaceAllMapped(RegExp(r'(?<=\d)\s*[xX]\s*(?=[\d(])'), (_) => ' * ')
      .replaceAllMapped(RegExp(r'\bx\b', caseSensitive: false), (_) => '*'));
}

/// Words between amounts that are really operators: "60 entre 3",
/// "2 y leche 3", "pan 2, leche 3", "100 menos 20".
String _wordOperators(String s) {
  return s
      .replaceAllMapped(
        RegExp(r'(?<=[\d)])\s+(?:dividido\s+(?:entre|por|en)|divided\s+by|entre|between)\s+(?=[\d(])', caseSensitive: false),
        (_) => ' / ',
      )
      .replaceAllMapped(RegExp(r'(?<=[\d)])\s+(?:por|times)\s+(?=[\d(])', caseSensitive: false), (_) => ' * ')
      .replaceAllMapped(RegExp(r'(?<=[\d)])\s+(?:menos|minus)\s+', caseSensitive: false), (_) => ' - ')
      .replaceAllMapped(RegExp(r'(?<=[\d)])\s+(?:y|and|m[aá]s|plus)\s+', caseSensitive: false), (_) => ' + ')
      .replaceAllMapped(RegExp(r'(?<=[\d)])\s*[,;]\s+(?=[A-Za-z\u00c0-\u024f\d])'), (_) => ' + ');
}

final RegExp _magnitudeRe = RegExp(r'(\d+(?:\.\d+)?)([kKmM])\b');

String _compact(double v) {
  if (v == v.roundToDouble() && v.abs() < 1e21) return v.toInt().toString();
  return v.toString();
}

String _expandMagnitudeSuffixes(String s) {
  return s.replaceAllMapped(_magnitudeRe, (m) {
    final num = double.parse(m.group(1)!);
    final mult = m.group(2)!.toLowerCase() == 'k' ? 1000.0 : 1000000.0;
    return _compact((num * mult * 100).round() / 100);
  });
}

String _stripMagnitudeSuffixes(String s) => s.replaceAllMapped(_magnitudeRe, (m) => m.group(1)!);

String _stripThousands(String s) {
  var out = s;
  var prev = '';
  while (out != prev) {
    prev = out;
    out = out.replaceAllMapped(RegExp(r'(\d),(\d)'), (m) => '${m.group(1)}${m.group(2)}');
  }
  return out;
}

String _escapeRegExp(String s) => s.replaceAllMapped(RegExp(r'[.*+?^${}()|\[\]\\]'), (m) => '\\${m.group(0)}');

({String label, String expr}) splitLabelAndExpr(String text, [Map<String, double> variables = const {}]) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return (label: '', expr: '');

  final names = variables.keys.toList()..sort((a, b) => b.length.compareTo(a.length));
  bool startsWithKnown(String word) =>
      RegExp('^${_escapeRegExp(word)}\\b', caseSensitive: false).hasMatch(trimmed);
  if (RegExp(r'^total\b', caseSensitive: false).hasMatch(trimmed)) {
    final firstWord = trimmed.split(RegExp(r'\s+')).first;
    return (label: firstWord, expr: trimmed);
  }
  String? knownName;
  for (final name in names) {
    if (startsWithKnown(name)) {
      knownName = name;
      break;
    }
  }
  if (knownName != null) {
    final afterName = trimmed.substring(knownName.length);
    if (RegExp(r'^\s*[+\-*/−–—]').hasMatch(afterName)) {
      final firstWord = trimmed.split(RegExp(r'\s+')).first;
      return (label: firstWord, expr: trimmed);
    }
  }

  final index = _firstDigitOrParen(trimmed);
  if (index == -1) {
    final afterPlus = trimmed.replaceFirst(RegExp(r'^\+(?=\s*[A-Za-z\u00c0-\u024f])'), '').trim();
    final known = RegExp(r'^total\b', caseSensitive: false).hasMatch(afterPlus) ||
        names.any((word) => RegExp('^${_escapeRegExp(word)}\\b', caseSensitive: false).hasMatch(afterPlus));
    if (known) {
      final firstWord = afterPlus.split(RegExp(r'\s+')).first;
      return (label: firstWord, expr: trimmed);
    }
    return (label: trimmed, expr: '');
  }
  if (RegExp(r'^[+\-−–—\s]+$').hasMatch(trimmed.substring(0, index))) {
    return (label: '', expr: trimmed);
  }
  return (label: trimmed.substring(0, index).trim(), expr: trimmed.substring(index).trim());
}

int _firstDigitOrParen(String text) {
  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if ((c.codeUnitAt(0) >= 48 && c.codeUnitAt(0) <= 57) || c == '(') return i;
  }
  return -1;
}

enum _TokKind { num, op, lparen, rparen }

class _Token {
  final _TokKind kind;
  final double value;
  final String op;
  const _Token.num(this.value)
      : kind = _TokKind.num,
        op = '';
  const _Token.op(this.op)
      : kind = _TokKind.op,
        value = 0;
  const _Token.lparen()
      : kind = _TokKind.lparen,
        value = 0,
        op = '';
  const _Token.rparen()
      : kind = _TokKind.rparen,
        value = 0,
        op = '';
}

List<_Token>? _tokenize(String expr) {
  final tokens = <_Token>[];
  var i = 0;
  while (i < expr.length) {
    final c = expr[i];
    if (c == ' ' || c == '\t') {
      i++;
      continue;
    }
    if (c == '(') {
      tokens.add(const _Token.lparen());
      i++;
      continue;
    }
    if (c == ')') {
      tokens.add(const _Token.rparen());
      i++;
      continue;
    }
    if (c == '+' || c == '-' || c == '*' || c == '/') {
      tokens.add(_Token.op(c));
      i++;
      continue;
    }
    if ((c.codeUnitAt(0) >= 48 && c.codeUnitAt(0) <= 57) || c == '.') {
      var j = i;
      var dots = 0;
      while (j < expr.length &&
          ((expr[j].codeUnitAt(0) >= 48 && expr[j].codeUnitAt(0) <= 57) || expr[j] == '.')) {
        if (expr[j] == '.') dots++;
        j++;
      }
      if (dots > 1) return null;
      final value = double.tryParse(expr.substring(i, j));
      if (value == null || !value.isFinite) return null;
      tokens.add(_Token.num(value));
      i = j;
      continue;
    }
    return null;
  }
  return tokens;
}

class _Parser {
  final List<_Token> tokens;
  int pos = 0;
  _Parser(this.tokens);

  double? parse() {
    final value = _parseExpr();
    if (value == null || pos != tokens.length) return null;
    return value;
  }

  _Token? get _peek => pos < tokens.length ? tokens[pos] : null;

  double? _parseExpr() {
    var value = _parseTerm();
    if (value == null) return null;
    for (;;) {
      final t = _peek;
      if (t != null && t.kind == _TokKind.op && (t.op == '+' || t.op == '-')) {
        pos++;
        final rhs = _parseTerm();
        if (rhs == null) return null;
        value = t.op == '+' ? value! + rhs : value! - rhs;
      } else {
        return value;
      }
    }
  }

  double? _parseTerm() {
    var value = _parseFactor();
    if (value == null) return null;
    for (;;) {
      final t = _peek;
      if (t != null && t.kind == _TokKind.op && (t.op == '*' || t.op == '/')) {
        pos++;
        final rhs = _parseFactor();
        if (rhs == null) return null;
        if (t.op == '/' && rhs == 0) return null;
        value = t.op == '*' ? value! * rhs : value! / rhs;
      } else {
        return value;
      }
    }
  }

  double? _parseFactor() {
    final t = _peek;
    if (t == null) return null;
    if (t.kind == _TokKind.op && (t.op == '+' || t.op == '-')) {
      pos++;
      final inner = _parseFactor();
      if (inner == null) return null;
      return t.op == '-' ? -inner : inner;
    }
    if (t.kind == _TokKind.num) {
      pos++;
      return t.value;
    }
    if (t.kind == _TokKind.lparen) {
      pos++;
      final inner = _parseExpr();
      final closing = _peek;
      if (inner == null || closing == null || closing.kind != _TokKind.rparen) return null;
      pos++;
      return inner;
    }
    return null;
  }
}

double? _evalArithmetic(String expr) {
  final tokens = _tokenize(expr);
  if (tokens == null || tokens.isEmpty) return null;
  final result = _Parser(tokens).parse();
  if (result == null || !result.isFinite) return null;
  return result;
}

String? _substituteIdentifiers(String expr, EvalContext ctx) {
  var out = expr;
  if (RegExp(r'\btotal\b', caseSensitive: false).hasMatch(out)) {
    if (ctx.totalValue == null) return null;
    out = out.replaceAllMapped(RegExp(r'\btotal\b', caseSensitive: false), (_) => '(${_compact(ctx.totalValue!)})');
  }
  final names = ctx.variables.keys.toList()..sort((a, b) => b.length.compareTo(a.length));
  for (final name in names) {
    if (name.isEmpty) continue;
    final re = RegExp('\\b${_escapeRegExp(name)}\\b', caseSensitive: false);
    if (re.hasMatch(out)) {
      out = out.replaceAllMapped(re, (_) => '(${_compact(ctx.variables[name]!)})');
    }
  }
  return out;
}

double? _evalCore(String expr, EvalContext ctx) {
  var s = applyQuantityUnits(expr);
  s = _normalizeOperators(s);
  s = _stripThousands(s);
  s = stripCurrencyTokens(s);
  s = _expandMagnitudeSuffixes(s);
  if (s.isEmpty) return null;

  final ofMatch = RegExp(r'^(-?\d+(?:\.\d+)?)\s*%\s*(of|de)\s+(.+)$', caseSensitive: false).firstMatch(s);
  if (ofMatch != null) {
    final pct = double.parse(ofMatch.group(1)!) / 100;
    final operand = _evalCore(ofMatch.group(3)!, ctx);
    if (operand == null) return null;
    return pct * operand;
  }

  if (RegExp(r'^-?\d+(?:\.\d+)?\s*%$').hasMatch(s)) {
    return double.parse(s.replaceAll('%', '')) / 100;
  }

  final pctMatch = RegExp(r'^(.*)([+\-*/])\s*(\d+(?:\.\d+)?)\s*%\s*$').firstMatch(s);
  if (pctMatch != null) {
    final left = _evalCore(pctMatch.group(1)!, ctx);
    if (left == null) return null;
    final p = double.parse(pctMatch.group(3)!) / 100;
    switch (pctMatch.group(2)) {
      case '+':
        return left + left * p;
      case '-':
        return left - left * p;
      case '*':
        return left * p;
      case '/':
        if (p == 0) return null;
        return left / p;
      default:
        return null;
    }
  }

  final substituted = _substituteIdentifiers(s, ctx);
  if (substituted == null) return null;
  if (!RegExp(r'^[\d+\-*/().\s]+$').hasMatch(substituted)) return null;
  return _evalArithmetic(substituted);
}

final RegExp _labelWordRe = RegExp(
  r"(^|\s)([A-Za-z\u00c0-\u024f][A-Za-z\u00c0-\u024f'’]*)[.,;:!?]?(?=\s|$)",
);

const Set<String> _mathWords = {'total', 'of', 'de', 'x'};
const Set<String> _unitConnectors = {'a', 'at', 'cada', 'por', 'c/u', 'each'};

bool _isLabelWord(String word, EvalContext ctx, {bool stripKnown = false}) {
  final lower = word.toLowerCase();
  if (_mathWords.contains(lower) || _unitConnectors.contains(lower)) return false;
  if (isUnitWord(word)) return false;
  if (!stripKnown) {
    for (final name in ctx.variables.keys) {
      if (name.toLowerCase().split(RegExp(r'\s+')).contains(lower)) return false;
    }
  }
  return true;
}

String _stripLabelWords(String expr, EvalContext ctx, {bool stripKnown = false}) {
  return expr.replaceAllMapped(_labelWordRe, (m) {
    final lead = m.group(1) ?? '';
    final word = m.group(2) ?? '';
    return _isLabelWord(word, ctx, stripKnown: stripKnown) ? lead : m.group(0)!;
  });
}

String _stripLabelConnectors(String expr) {
  if (expr.contains('%')) return expr;
  return expr.replaceAll(RegExp(r'\b(?:de|of)\b', caseSensitive: false), ' ');
}

double? _evalIgnoringLabelWords(String expr, EvalContext ctx) {
  var candidate = expr;
  for (;;) {
    final value = _evalCore(candidate, ctx);
    if (value != null) return value;
    var stripped = _stripLabelWords(candidate, ctx);
    if (stripped == candidate) stripped = _stripLabelWords(candidate, ctx, stripKnown: true);
    if (stripped == candidate) stripped = _stripLabelConnectors(candidate);
    if (stripped == candidate) return null;
    candidate = stripped;
  }
}

final RegExp _fractionRe = RegExp(
  r'\(?\s*\b(?:(?:la|a|the|one)\s+)?(mitad|half|tercio|tercera\s+parte|third|cuarto|cuarta\s+parte|quarter)\b(?:\s+(?:de|of)\b)?\s*\)?',
  caseSensitive: false,
);

double _fractionDivisor(String word) {
  final w = word.toLowerCase();
  if (w.startsWith('mitad') || w == 'half') return 2;
  if (w.startsWith('ter') || w == 'third') return 3;
  return 4;
}

double? evaluateLine(String text, [EvalContext? context]) {
  final ctx = context ?? emptyContext;
  if (text.trim().isEmpty) return null;
  if (isCommentLine(text)) return null;
  var source = _wordOperators(normalizeFreeText(isWhatIfLine(text) ? stripWhatIfMarker(text) : text));
  var divisor = 1.0;
  final fraction = _fractionRe.firstMatch(source);
  if (fraction != null && RegExp(r'\d').hasMatch(source)) {
    divisor = _fractionDivisor(fraction.group(1)!);
    source = source.replaceRange(fraction.start, fraction.end, ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  }
  final split = splitLabelAndExpr(source, ctx.variables);
  if (split.expr.isEmpty) return null;
  final value = _evalIgnoringLabelWords(split.expr, ctx);
  if (value == null || !value.isFinite) return null;
  return (value / divisor * 100).round() / 100;
}

String _groupThousands(String digits) {
  final parts = digits.split('.');
  final intPart = parts[0];
  final group = CalcSettings.decimalComma ? '.' : ',';
  final decimal = CalcSettings.decimalComma ? ',' : '.';
  final out = StringBuffer();
  for (var i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) out.write(group);
    out.write(intPart[i]);
  }
  if (parts.length > 1) out.write('$decimal${parts[1]}');
  return out.toString();
}

String formatCurrency(double value, [String? code, bool showCents = true]) {
  final info = resolveCurrency(code);
  final digits = showCents ? info.decimals : 0;
  final abs = _groupThousands(value.abs().toStringAsFixed(digits));
  final sign = value < 0 ? minusSign : '';
  return '${displaySymbol(info)}$sign$abs';
}

String formatNumber(double value, [String? code]) {
  final info = resolveCurrency(code);
  return _groupThousands(value.abs().toStringAsFixed(info.decimals));
}

String formatAmount(double value) {
  final rounded = (value * 100).round() / 100;
  final text = rounded == rounded.truncateToDouble() ? rounded.toInt().toString() : rounded.toStringAsFixed(2);
  return _groupThousands(text);
}
