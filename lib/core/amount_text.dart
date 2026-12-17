/// Parses a human formatted amount such as `1,234.56`, `1.234,56`,
/// `59.900` (Colombia) or `12,50` into a number.
///
/// Rules:
/// - Both separators present: the rightmost one is the decimal separator.
/// - One separator used several times: it is a thousands separator.
/// - One separator with exactly 3 digits after it: thousands separator
///   (`59.900` = 59900, `1,234` = 1234), except `0.750` which is decimal.
/// - Otherwise it is the decimal separator.
double? parseLocalizedAmount(String raw) {
  var s = raw.replaceAll(RegExp(r'[^0-9.,]'), '');
  if (s.isEmpty) return null;
  final dots = '.'.allMatches(s).length;
  final commas = ','.allMatches(s).length;
  if (dots > 0 && commas > 0) {
    final decimalIsComma = s.lastIndexOf(',') > s.lastIndexOf('.');
    if (decimalIsComma) {
      s = s.replaceAll('.', '').replaceAll(',', '.');
    } else {
      s = s.replaceAll(',', '');
    }
    final firstDot = s.indexOf('.');
    if (firstDot >= 0) {
      final rest = s.substring(firstDot + 1).replaceAll('.', '');
      s = '${s.substring(0, firstDot)}.$rest';
    }
  } else if (dots > 0 || commas > 0) {
    final sep = dots > 0 ? '.' : ',';
    final parts = s.split(sep);
    if (parts.length > 2) {
      s = parts.join();
    } else {
      final whole = parts[0];
      final frac = parts[1];
      if (frac.isEmpty) {
        s = whole;
      } else if (frac.length == 3 && whole.isNotEmpty && whole != '0') {
        s = '$whole$frac';
      } else {
        s = '$whole.$frac';
      }
    }
  }
  final value = double.tryParse(s);
  return value != null && value.isFinite ? value : null;
}

/// Plain decimal representation accepted by the note evaluator (no thousands
/// separators). Whole amounts lose the `.00` suffix.
String formatAmountForLine(double value) {
  final rounded = (value * 100).round() / 100;
  return rounded == rounded.truncateToDouble() ? rounded.toInt().toString() : rounded.toStringAsFixed(2);
}
