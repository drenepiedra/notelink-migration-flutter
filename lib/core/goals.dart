import 'categories.dart';
import 'currency.dart';
import 'evaluator.dart';
import 'models.dart';

/// Savings goals written as text: `meta viaje 500` sets a goal and every
/// `ahorro viaje 50`, in any note, moves it forward. Nothing is stored: the
/// progress is computed from the notes each time.
class SavingsGoal {
  /// What the goal is for, without accents or connectors ("viaje playa").
  final String key;
  final double target;
  final String currency;
  const SavingsGoal(this.key, this.target, this.currency);
}

final RegExp _goalRe = RegExp(r'^\s*(?:meta|goal)\b(.*)$', caseSensitive: false);

/// "meta ads 200" is an advertising bill, not a savings goal.
final RegExp _metaBrandRe = RegExp(r'^\s*(?:ads?|quest|business|verified|platforms)\b', caseSensitive: false);

final RegExp _savingRe = RegExp(
  r'^\s*(?:ahorros?|ahorr[eé]|aporte|abono\s+(?:a\s+)?meta|savings?|saved|save)(?![A-Za-z\u00c0-\u024f])(.*)$',
  caseSensitive: false,
);

const Set<String> _connectors = {
  'de', 'del', 'la', 'el', 'los', 'las', 'en', 'para', 'por', 'mi', 'un', 'una', 'al', 'a', 'ahorro',
  'the', 'of', 'for', 'my', 'an', 'to', 'saving', 'savings',
};

String _keyOf(String rest) => wordsOf(stripCurrencyTokens(normalizeFreeText(rest)))
    .split(' ')
    .where((w) => w.isNotEmpty && !_connectors.contains(w) && !RegExp(r'^\d').hasMatch(w))
    .join(' ');

String _currencyOf(String text) => (detectCurrency(text) ?? resolveCurrency(null).code).toUpperCase();

/// The goal set by a line, or null when the line is something else.
SavingsGoal? parseGoal(String text) {
  final rest = _goalRe.firstMatch(text)?.group(1);
  if (rest == null || _metaBrandRe.hasMatch(rest)) return null;
  final target = evaluateLine('meta $rest');
  if (target == null || target <= 0) return null;
  return SavingsGoal(_keyOf(rest), target, _currencyOf(text));
}

/// What has been saved for each goal (by [SavingsGoal.key] and currency) with
/// the "ahorro …" lines of every note. A saving that fits several goals counts
/// only for the most specific one: "ahorro viaje playa 50" goes to "viaje
/// playa" before "viaje".
class SavingsProgress {
  final Map<(String, String), double> _saved;
  const SavingsProgress._(this._saved);

  double savedFor(SavingsGoal goal) => _saved[(goal.key, goal.currency)] ?? 0;

  factory SavingsProgress.of(List<Note> notes) {
    final goals = <(String, String)>{};
    final savings = <({Set<String> words, double amount, String currency})>[];
    for (final note in notes) {
      for (final line in note.lines.skip(1)) {
        if (!line.isText) continue;
        final goal = parseGoal(line.text);
        if (goal != null) {
          goals.add((goal.key, goal.currency));
          continue;
        }
        final rest = _savingRe.firstMatch(line.text)?.group(1);
        if (rest == null) continue;
        final amount = evaluateLine(line.text);
        if (amount == null) continue;
        savings.add((words: _keyOf(rest).split(' ').toSet(), amount: amount, currency: _currencyOf(line.text)));
      }
    }
    final saved = <(String, String), double>{};
    for (final s in savings) {
      (String, String)? best;
      var bestWords = 0;
      for (final goal in goals) {
        final words = goal.$1.split(' ');
        if (goal.$2 != s.currency || words.length <= bestWords || !s.words.containsAll(words)) continue;
        best = goal;
        bestWords = words.length;
      }
      if (best != null) saved[best] = (((saved[best] ?? 0) + s.amount) * 100).round() / 100;
    }
    return SavingsProgress._(saved);
  }
}
