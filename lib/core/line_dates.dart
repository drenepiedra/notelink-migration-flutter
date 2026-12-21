import 'calc_settings.dart';

/// A date written inside a line ("ayer", "el lunes", "15/05", "15 de mayo").
class LineDate {
  final DateTime date;
  final int start;
  final int end;
  const LineDate(this.date, this.start, this.end);
}

const Map<String, int> _months = {
  'enero': 1, 'ene': 1, 'january': 1, 'jan': 1,
  'febrero': 2, 'feb': 2, 'february': 2,
  'marzo': 3, 'mar': 3, 'march': 3,
  'abril': 4, 'abr': 4, 'april': 4, 'apr': 4,
  'mayo': 5, 'may': 5,
  'junio': 6, 'jun': 6, 'june': 6,
  'julio': 7, 'jul': 7, 'july': 7,
  'agosto': 8, 'ago': 8, 'august': 8, 'aug': 8,
  'septiembre': 9, 'setiembre': 9, 'sep': 9, 'sept': 9, 'september': 9,
  'octubre': 10, 'oct': 10, 'october': 10,
  'noviembre': 11, 'nov': 11, 'november': 11,
  'diciembre': 12, 'dic': 12, 'december': 12, 'dec': 12,
};

const Map<String, int> _weekdays = {
  'lunes': DateTime.monday, 'monday': DateTime.monday,
  'martes': DateTime.tuesday, 'tuesday': DateTime.tuesday,
  'miercoles': DateTime.wednesday, 'miércoles': DateTime.wednesday, 'wednesday': DateTime.wednesday,
  'jueves': DateTime.thursday, 'thursday': DateTime.thursday,
  'viernes': DateTime.friday, 'friday': DateTime.friday,
  'sabado': DateTime.saturday, 'sábado': DateTime.saturday, 'saturday': DateTime.saturday,
  'domingo': DateTime.sunday, 'sunday': DateTime.sunday,
};

final String _monthAlt = (_months.keys.toList()..sort((a, b) => b.length.compareTo(a.length))).join('|');
final String _weekdayAlt = _weekdays.keys.join('|');
const String _l = r'A-Za-z\u00c0-\u024f';

final RegExp _relativeRe = RegExp(
  '(?<![$_l])(?:anteayer|antier|antes de ayer|ayer|hoy|day before yesterday|yesterday|today)(?![$_l])',
  caseSensitive: false,
);
final RegExp _weekdayRe = RegExp(
  '(?<![$_l])(?:(?:el|este|on|last|el pasado)\\s+)?($_weekdayAlt)(?:\\s+pasado)?(?![$_l])',
  caseSensitive: false,
);
final RegExp _dayMonthRe = RegExp(
  '(?<![${_l}0-9])(?:el\\s+)?([0-3]?[0-9])\\s*(?:de\\s+)?($_monthAlt)\\.?(?:\\s+(?:de\\s+)?(20[0-9]{2}))?(?![$_l])',
  caseSensitive: false,
);
final RegExp _monthDayRe = RegExp(
  '(?<![$_l])($_monthAlt)\\.?\\s+([0-3]?[0-9])(?:st|nd|rd|th)?(?:,?\\s+(20[0-9]{2}))?(?![${_l}0-9])',
  caseSensitive: false,
);
final RegExp _slashRe = RegExp(r'(?<![\d.,/])([0-3]?\d)[/-]([01]?\d)(?:[/-](\d{2}|\d{4}))?(?![\d.,/])');

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime? _safeDate(int year, int month, int day) {
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  final d = DateTime(year, month, day);
  if (d.month != month) return null;
  return d;
}

/// A date with no year is the most recent one not after [now].
DateTime? _withoutYear(int month, int day, DateTime now) {
  final d = _safeDate(now.year, month, day);
  if (d == null) return null;
  return d.isAfter(_day(now)) ? _safeDate(now.year - 1, month, day) : d;
}

bool _hasOtherNumber(String text, int start, int end) =>
    RegExp(r'\d').hasMatch(text.substring(0, start) + text.substring(end));

/// Finds the first date written in [text]. Slash dates ("15/05") count only
/// when the line has another number, so "pizza 12/3" stays a division.
LineDate? findLineDate(String text, {DateTime? now}) {
  final ref = now ?? DateTime.now();
  final rel = _relativeRe.firstMatch(text);
  if (rel != null) {
    final w = rel.group(0)!.toLowerCase();
    final back = w == 'hoy' || w == 'today'
        ? 0
        : (w == 'ayer' || w == 'yesterday')
            ? 1
            : 2;
    return LineDate(_day(ref).subtract(Duration(days: back)), rel.start, rel.end);
  }
  final dm = _dayMonthRe.firstMatch(text);
  if (dm != null) {
    final day = int.parse(dm.group(1)!);
    final month = _months[dm.group(2)!.toLowerCase()]!;
    final year = dm.group(3) != null ? int.parse(dm.group(3)!) : null;
    final d = year != null ? _safeDate(year, month, day) : _withoutYear(month, day, ref);
    if (d != null) return LineDate(d, dm.start, dm.end);
  }
  final md = _monthDayRe.firstMatch(text);
  if (md != null) {
    final month = _months[md.group(1)!.toLowerCase()]!;
    final day = int.parse(md.group(2)!);
    final year = md.group(3) != null ? int.parse(md.group(3)!) : null;
    final d = year != null ? _safeDate(year, month, day) : _withoutYear(month, day, ref);
    // "mar 3" could be the sea; only accept when another number is the amount.
    if (d != null && _hasOtherNumber(text, md.start, md.end)) return LineDate(d, md.start, md.end);
  }
  for (final m in _slashRe.allMatches(text)) {
    if (!_hasOtherNumber(text, m.start, m.end)) continue;
    var a = int.parse(m.group(1)!);
    var b = int.parse(m.group(2)!);
    final dayFirst = CalcSettings.language != 'en';
    final day = dayFirst ? a : b;
    final month = dayFirst ? b : a;
    int? year;
    if (m.group(3) != null) {
      year = int.parse(m.group(3)!);
      if (year < 100) year += 2000;
    }
    final d = year != null ? _safeDate(year, month, day) : _withoutYear(month, day, ref);
    if (d != null) return LineDate(d, m.start, m.end);
  }
  final wd = _weekdayRe.firstMatch(text);
  if (wd != null) {
    final target = _weekdays[wd.group(1)!.toLowerCase()]!;
    var d = _day(ref);
    while (d.weekday != target) {
      d = d.subtract(const Duration(days: 1));
    }
    return LineDate(d, wd.start, wd.end);
  }
  return null;
}

/// [text] without the date written in it.
String stripLineDate(String text) {
  final found = findLineDate(text);
  if (found == null) return text;
  return (text.substring(0, found.start) + ' ' + text.substring(found.end)).replaceAll(RegExp(r'\s+'), ' ').trim();
}
