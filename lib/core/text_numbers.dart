import 'amount_text.dart';
import 'calc_settings.dart';

/// Rewrites the numbers a person types freely into the plain form the
/// evaluator reads (`1234.56`, no thousands separators):
///
/// - Localized amounts: `12,50` → `12.50`, `1.200` → `1200`,
///   `1.250,75` → `1250.75`, `1,200` → `1200`.
/// - Spoken multipliers: `10 mil` → `10000`, `20 lucas` → `20000`,
///   `2 palos` / `2 millones` → `2000000`.
/// - Number words: `veinte` → `20`, `doscientos cincuenta` → `250`,
///   `twenty five` → `25`.
///
/// Text that is already plain is returned unchanged.
String normalizeNumberText(String input) {
  if (input.isEmpty) return input;
  var s = _normalizeLocalizedNumbers(input);
  s = _applyMultiplierWords(s);
  s = _replaceNumberWords(s);
  s = _applyMultiplierWords(s);
  return s;
}

// A run of digits with at least one inner separator.
final RegExp _localizedNumberRe = RegExp(r'(?<![\d.,])\d+(?:[.,]\d+)+(?![\d])');

String _compact(double v) {
  if (v == v.roundToDouble() && v.abs() < 1e15) return v.toInt().toString();
  final fixed = v.toStringAsFixed(6);
  return fixed.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
}

String _normalizeLocalizedNumbers(String s) {
  return s.replaceAllMapped(_localizedNumberRe, (m) {
    final raw = m.group(0)!;
    // `2..5` and similar malformed input stay as typed so the evaluator
    // rejects them instead of guessing.
    if (raw.contains('..') || raw.contains(',,') || raw.contains('.,') || raw.contains(',.')) return raw;
    final value = parseLocalizedAmount(raw);
    if (value == null) return raw;
    // Already plain ("3.20"): keep it as typed.
    if (double.tryParse(raw) == value) return raw;
    return _compact(value);
  });
}

final RegExp _thousandWordRe = RegExp(
  r'(\d+(?:\.\d+)?)\s*(?:mil|lucas?|thousand)(?![A-Za-z\u00c0-\u024f])',
  caseSensitive: false,
);
final RegExp _millionWordRe = RegExp(
  r'(\d+(?:\.\d+)?)\s*(?:millones|mill[oó]n|palos?|millions?)(?![A-Za-z\u00c0-\u024f])',
  caseSensitive: false,
);

String _applyMultiplierWords(String s) {
  var out = s.replaceAllMapped(_millionWordRe, (m) {
    final v = double.parse(m.group(1)!) * 1000000;
    return _compact((v * 100).round() / 100);
  });
  out = out.replaceAllMapped(_thousandWordRe, (m) {
    final v = double.parse(m.group(1)!) * 1000;
    return _compact((v * 100).round() / 100);
  });
  return out;
}

String _fold(String w) => w
    .toLowerCase()
    .replaceAll('á', 'a')
    .replaceAll('é', 'e')
    .replaceAll('í', 'i')
    .replaceAll('ó', 'o')
    .replaceAll('ú', 'u')
    .replaceAll('ü', 'u');

const Map<String, int> _esUnits = {
  'cero': 0,
  'uno': 1,
  'un': 1,
  'una': 1,
  'dos': 2,
  'tres': 3,
  'cuatro': 4,
  'cinco': 5,
  'seis': 6,
  'siete': 7,
  'ocho': 8,
  'nueve': 9,
  'diez': 10,
  'once': 11,
  'doce': 12,
  'trece': 13,
  'catorce': 14,
  'quince': 15,
  'dieciseis': 16,
  'diecisiete': 17,
  'dieciocho': 18,
  'diecinueve': 19,
  'veinte': 20,
  'veintiuno': 21,
  'veintiun': 21,
  'veintiuna': 21,
  'veintidos': 22,
  'veintitres': 23,
  'veinticuatro': 24,
  'veinticinco': 25,
  'veintiseis': 26,
  'veintisiete': 27,
  'veintiocho': 28,
  'veintinueve': 29,
  'treinta': 30,
  'cuarenta': 40,
  'cincuenta': 50,
  'sesenta': 60,
  'setenta': 70,
  'ochenta': 80,
  'noventa': 90,
  'cien': 100,
  'ciento': 100,
  'doscientos': 200,
  'doscientas': 200,
  'trescientos': 300,
  'trescientas': 300,
  'cuatrocientos': 400,
  'cuatrocientas': 400,
  'quinientos': 500,
  'quinientas': 500,
  'seiscientos': 600,
  'seiscientas': 600,
  'setecientos': 700,
  'setecientas': 700,
  'ochocientos': 800,
  'ochocientas': 800,
  'novecientos': 900,
  'novecientas': 900,
};

const Map<String, int> _enUnits = {
  'zero': 0,
  'one': 1,
  'two': 2,
  'three': 3,
  'four': 4,
  'five': 5,
  'six': 6,
  'seven': 7,
  'eight': 8,
  'nine': 9,
  'ten': 10,
  'eleven': 11,
  'twelve': 12,
  'thirteen': 13,
  'fourteen': 14,
  'fifteen': 15,
  'sixteen': 16,
  'seventeen': 17,
  'eighteen': 18,
  'nineteen': 19,
  'twenty': 20,
  'thirty': 30,
  'forty': 40,
  'fifty': 50,
  'sixty': 60,
  'seventy': 70,
  'eighty': 80,
  'ninety': 90,
};

const Set<String> _thousandWords = {'mil', 'thousand'};
const Set<String> _millionWords = {'millon', 'millones', 'million', 'millions'};
const Set<String> _connectors = {'y', 'and'};
const Set<String> _weakOnes = {'un', 'una', 'uno', 'one'};

int? _smallValue(String folded) {
  final es = _esUnits[folded];
  // "once" is eleven in Spanish but "one time" in English.
  if (es != null && !(folded == 'once' && CalcSettings.language == 'en')) return es;
  return _enUnits[folded];
}

bool _isNumberWord(String folded) =>
    _smallValue(folded) != null ||
    folded == 'hundred' ||
    _thousandWords.contains(folded) ||
    _millionWords.contains(folded);

final RegExp _wordRe = RegExp(r'[A-Za-z\u00c0-\u024f]+');

String _replaceNumberWords(String s) {
  final matches = _wordRe.allMatches(s).toList();
  if (matches.isEmpty) return s;
  final out = StringBuffer();
  var cursor = 0;
  var i = 0;
  while (i < matches.length) {
    final folded = _fold(matches[i].group(0)!);
    if (!_isNumberWord(folded)) {
      i++;
      continue;
    }
    // Collect a run of number words, allowing "y"/"and" between them and
    // only whitespace (or hyphens) in between.
    var j = i;
    final words = <String>[folded];
    while (j + 1 < matches.length) {
      final gap = s.substring(matches[j].end, matches[j + 1].start);
      if (!RegExp(r'^[\s-]+$').hasMatch(gap)) break;
      final next = _fold(matches[j + 1].group(0)!);
      if (_isNumberWord(next)) {
        words.add(next);
        j++;
        continue;
      }
      if (_connectors.contains(next) && j + 2 < matches.length) {
        final gap2 = s.substring(matches[j + 1].end, matches[j + 2].start);
        final after = _fold(matches[j + 2].group(0)!);
        if (RegExp(r'^[\s-]+$').hasMatch(gap2) && _isNumberWord(after)) {
          words.add(after);
          j += 2;
          continue;
        }
      }
      break;
    }
    // A lone "un/una/one" is an article, not a number ("un café 3").
    final meaningful = words.any((w) => !_weakOnes.contains(w));
    final value = meaningful ? _wordsValue(words) : null;
    if (value != null) {
      // Don't glue a number word to digits ("20 veinte").
      out.write(s.substring(cursor, matches[i].start));
      out.write(_compact(value.toDouble()));
      cursor = matches[j].end;
    }
    i = j + 1;
  }
  out.write(s.substring(cursor));
  return out.toString();
}

int? _wordsValue(List<String> words) {
  var total = 0;
  var current = 0;
  var any = false;
  for (final w in words) {
    if (w == 'hundred') {
      current = (current == 0 ? 1 : current) * 100;
      any = true;
    } else if (_thousandWords.contains(w)) {
      total += (current == 0 ? 1 : current) * 1000;
      current = 0;
      any = true;
    } else if (_millionWords.contains(w)) {
      total = (total + (current == 0 ? 1 : current)) * 1000000;
      current = 0;
      any = true;
    } else {
      final v = _smallValue(w);
      if (v == null) return null;
      current += v;
      any = true;
    }
  }
  return any ? total + current : null;
}
