import 'dart:math' as math;

import 'calc_settings.dart';
import 'text_numbers.dart';

/// Text of a dictation, ready for a note line.
class DictationResult {
  final String text;

  /// The text as the engine wrote it, when an amount was corrected in [text].
  final String? uncorrected;

  const DictationResult(this.text, {this.uncorrected});
}

/// How close (in log probability) the reading with one more zero has to be to
/// win. Measured on synthetic voices saying 570 amounts: with this margin the
/// right ones go from 51 % to 91 %, and 2 that were right get a zero too many.
const double _lostZeroMargin = -2.3;

final RegExp _amountRe = RegExp(r'\d+(?:[.,]\d+)*(?:\s+(?:mil(?:l[oó]n|lones)?|thousand|millions?)(?![A-Za-z\u00c0-\u024f]))?');

/// Builds the line from what TinyASR heard: a list of pieces, each with its
/// `words` and the hypotheses (`alts`: text and log probability) behind them.
///
/// TinyASR often drops a zero when a phrase ends in "mil": "taxi ocho mil" is
/// written "Taxi 800." with "Taxi 8000." right behind. For a real 800 that
/// second reading is far away, so its distance tells both apart.
DictationResult dictationFromPieces(List<dynamic> pieces) {
  final fixed = StringBuffer();
  final raw = StringBuffer();
  for (final piece in pieces.whereType<Map>()) {
    final text = wordsText(piece['words']);
    if (text.isEmpty) continue;
    if (raw.isNotEmpty) {
      raw.write(' ');
      fixed.write(' ');
    }
    raw.write(text);
    fixed.write(_restoreZeros(text, _hypotheses(piece['alts'])));
  }
  final text = tidyDictation(fixed.toString());
  final asHeard = tidyDictation(raw.toString());
  return DictationResult(text, uncorrected: asHeard == text ? null : asHeard);
}

/// The text of a JSON list of words (`text`, and `join` when a word goes
/// without a space before it).
String wordsText(Object? words) {
  if (words is! List) return '';
  final out = StringBuffer();
  for (final word in words.whereType<Map>()) {
    if (out.isNotEmpty && word['join'] != true) out.write(' ');
    out.write(word['text'] ?? '');
  }
  return out.toString().trim();
}

List<({String text, double logp})> _hypotheses(Object? alts) => [
      if (alts is List)
        for (final alt in alts.whereType<Map>())
          if (alt['logp'] is num) (text: '${alt['text']}', logp: (alt['logp'] as num).toDouble()),
    ];

double? _value(String amount) => double.tryParse(normalizeNumberText(amount));

String _restoreZeros(String text, List<({String text, double logp})> hypotheses) {
  if (hypotheses.length < 2) return text;
  final amounts = _amountRe.allMatches(text).toList();
  final heard = _amountRe.allMatches(hypotheses.first.text).map((m) => m.group(0)).toList();
  // The hypotheses only speak for this text if they hold the same amounts.
  if (amounts.length != heard.length) return text;
  for (var i = 0; i < heard.length; i++) {
    if (amounts[i].group(0) != heard[i]) return text;
  }
  final readings = [
    for (final h in hypotheses)
      (values: _amountRe.allMatches(h.text).map((m) => _value(m.group(0)!)).toList(), weight: math.exp(h.logp)),
  ].where((r) => r.values.length == amounts.length).toList();

  final out = StringBuffer();
  var cursor = 0;
  for (var i = 0; i < amounts.length; i++) {
    final written = amounts[i].group(0)!;
    out.write(text.substring(cursor, amounts[i].end));
    cursor = amounts[i].end;
    if (!RegExp(r'^[1-9]\d*00$').hasMatch(written)) continue;
    final value = double.parse(written);
    double weightOf(double v) => readings.fold(0, (sum, r) => r.values[i] == v ? sum + r.weight : sum);
    final same = weightOf(value);
    if (same == 0) continue;
    // One zero ("doce mil" as 1200) or two ("doscientos mil" as 2000).
    for (final factor in const [10, 100]) {
      final candidate = value * factor;
      final weight = weightOf(candidate);
      if (weight == 0 || math.log(weight / same) < _lostZeroMargin) break;
      if (candidate % 1000 == 0) out.write(factor == 10 || value * 10 % 1000 == 0 ? '0' : '00');
    }
  }
  out.write(text.substring(cursor));
  return out.toString();
}

/// Turns dictated prose into the way people write in a note: no closing full
/// stop, "3 con 75" as 3.75, and commas between expenses.
String tidyDictation(String input) {
  var s = input.replaceAll(RegExp(r'\s+'), ' ').trim();
  s = s.replaceAll(RegExp(r'[¿¡?!…]+|\.{2,}'), '');
  s = s.replaceFirst(RegExp(r'[\s.,;:]+$'), '');
  // "Café 2. Pan 3" are two expenses; "Gasolina, 2500" is one.
  s = s.replaceAll(RegExp(r'(?<=\d)\.\s+(?=[A-Za-z\u00c0-\u024f])'), ', ');
  s = s.replaceAll(RegExp(r'(?<=[A-Za-z\u00c0-\u024f]),\s+(?=\d)'), ' ');
  // "cuarenta y ocho mil" can come as "40 y 8000" or "40 y 8 mil".
  s = s.replaceAllMapped(
    RegExp(r'(?<![\d.,])([3-9])0 y ([1-9])(\d00| mil)?(?![\d.,]*\d)', caseSensitive: false),
    (m) => '${m.group(1)}${m.group(2)}${m.group(3) ?? ''}',
  );
  final decimal = CalcSettings.decimalComma ? ',' : '.';
  s = s.replaceAllMapped(
    RegExp(r'(?<![\w.,\u00c0-\u024f])(\d+|[A-Za-z\u00c0-\u024f]+) con (\d{2})(?![\d.,]*\d|\s+mil)', caseSensitive: false),
    (m) {
      final whole = normalizeNumberText(m.group(1)!);
      return RegExp(r'^\d+$').hasMatch(whole) ? '$whole$decimal${m.group(2)}' : m.group(0)!;
    },
  );
  return s.trim();
}

/// The amount of [uncorrected] that reads differently in [text].
String changedAmount(String text, String uncorrected) {
  final now = _amountRe.allMatches(text).map((m) => m.group(0)!).toList();
  final before = _amountRe.allMatches(uncorrected).map((m) => m.group(0)!).toList();
  for (var i = 0; i < before.length; i++) {
    if (i >= now.length || now[i] != before[i]) return before[i];
  }
  return uncorrected;
}

/// The words shown while speaking, from the events of the engine.
class LiveTranscript {
  final List<Object?> _done = [];
  String _open = '';

  String get text => [wordsText(_done), _open].where((s) => s.isNotEmpty).join(' ');

  void add(List<dynamic> events) {
    for (final event in events.whereType<Map>()) {
      switch (event['type']) {
        case 'commit':
          _done.addAll((event['words'] as List?) ?? const []);
          _open = '';
        case 'replace':
          _done
            ..clear()
            ..addAll((event['words'] as List?) ?? const []);
          _open = '';
        case 'partial':
          _open = wordsText([...(event['open'] as List?) ?? const [], ...(event['tail'] as List?) ?? const []]);
      }
    }
  }
}
