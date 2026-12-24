import 'package:intl/intl.dart';

DateTime startOfDay(DateTime d) => DateTime(d.year, d.month, d.day);

String dayGroupOf(int timestamp, [int? now]) {
  final date = startOfDay(DateTime.fromMillisecondsSinceEpoch(timestamp));
  final today = startOfDay(DateTime.fromMillisecondsSinceEpoch(now ?? DateTime.now().millisecondsSinceEpoch));
  final diff = DateTime.utc(today.year, today.month, today.day)
      .difference(DateTime.utc(date.year, date.month, date.day))
      .inDays;
  if (diff <= 0) return 'today';
  if (diff == 1) return 'yesterday';
  return 'older';
}

String _capitalize(String value) =>
    value.isEmpty ? value : value[0].toUpperCase() + value.substring(1);

String groupLabel(String group, {int? timestamp, String language = 'en'}) {
  if (group == 'today') return language == 'es' ? 'Hoy' : 'Today';
  if (group == 'yesterday') return language == 'es' ? 'Ayer' : 'Yesterday';
  if (timestamp != null) {
    return DateFormat('d MMM', language).format(DateTime.fromMillisecondsSinceEpoch(timestamp));
  }
  return '';
}

String timeLabel(int timestamp, String language, {int? now}) {
  final current = now ?? DateTime.now().millisecondsSinceEpoch;
  final group = dayGroupOf(timestamp, current);
  if (group == 'today') {
    final mins = ((current - timestamp) / 60000).round().clamp(0, 1 << 30);
    if (mins < 1) return language == 'es' ? 'Hace un momento' : 'Just now';
    if (mins < 60) return language == 'es' ? 'Hace $mins min' : '$mins min ago';
    return language == 'es' ? 'Hace ${mins ~/ 60} h' : '${mins ~/ 60} h ago';
  }
  return DateFormat('HH:mm').format(DateTime.fromMillisecondsSinceEpoch(timestamp));
}

String dateLabel(int timestamp, String language) =>
    DateFormat('d MMM y', language).format(DateTime.fromMillisecondsSinceEpoch(timestamp));

/// Day in numbers, as in "2/2/26" (month first in English).
String shortDateLabel(int timestamp, String language) =>
    DateFormat(language == 'es' ? 'd/M/yy' : 'M/d/yy').format(DateTime.fromMillisecondsSinceEpoch(timestamp));

String dateLabelLong(DateTime date, String language) =>
    _capitalize(DateFormat('EEEE d MMMM', language).format(date));

String monthLabel(DateTime date, String language) =>
    _capitalize(DateFormat('MMMM y', language).format(date));

String twoDigits(int v) => v.toString().padLeft(2, '0');

String dayKey(DateTime d) => '${d.year}-${twoDigits(d.month)}-${twoDigits(d.day)}';

DateTime? parseDayKey(String key) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(key);
  if (m == null) return null;
  final y = int.parse(m.group(1)!);
  final mo = int.parse(m.group(2)!);
  final d = int.parse(m.group(3)!);
  if (mo < 1 || mo > 12 || d < 1 || d > 31) return null;
  final date = DateTime(y, mo, d);
  if (date.year != y || date.month != mo || date.day != d) return null;
  return date;
}

int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

int absoluteMonth(DateTime d) => d.year * 12 + d.month;

String? monthlyOccurrenceKey(String date, int year, int month) {
  final anchor = parseDayKey(date);
  if (anchor == null) return null;
  if (year * 12 + month < absoluteMonth(anchor)) return null;
  final day = anchor.day < daysInMonth(year, month) ? anchor.day : daysInMonth(year, month);
  return dayKey(DateTime(year, month, day));
}

String? occurrenceKeyInMonth(String date, String? recurrence, int year, int month) {
  if (recurrence == 'monthly') return monthlyOccurrenceKey(date, year, month);
  final d = parseDayKey(date);
  if (d == null || d.year != year || d.month != month) return null;
  return date;
}

Map<String, List<int>> entriesForRangeIndices(
  List<dynamic> entries,
  String startKey,
  String endKey,
) {
  final map = <String, List<int>>{};
  final start = parseDayKey(startKey);
  final end = parseDayKey(endKey);
  if (start == null || end == null || startKey.compareTo(endKey) > 0) return map;

  void push(String key, int index) => map.putIfAbsent(key, () => []).add(index);

  final startMonth = absoluteMonth(start);
  final endMonth = absoluteMonth(end);
  for (var i = 0; i < entries.length; i++) {
    final entry = entries[i];
    final date = entry.date as String;
    final recurrence = entry.recurrence as String?;
    final anchor = parseDayKey(date);
    if (anchor == null) continue;
    if (recurrence == 'monthly') {
      final from = startMonth > absoluteMonth(anchor) ? startMonth : absoluteMonth(anchor);
      for (var index = from; index <= endMonth; index++) {
        final year = index ~/ 12;
        final month = index % 12;
        final key = monthlyOccurrenceKey(date, year, month);
        if (key != null && key.compareTo(startKey) >= 0 && key.compareTo(endKey) <= 0) {
          push(key, i);
        }
      }
    } else if (date.compareTo(startKey) >= 0 && date.compareTo(endKey) <= 0) {
      push(date, i);
    }
  }
  return map;
}

DateTime? entryDateTime(String date, String time) {
  final dateMatch = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(date);
  final timeMatch = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(time);
  if (dateMatch == null || timeMatch == null) return null;
  final y = int.parse(dateMatch.group(1)!);
  final mo = int.parse(dateMatch.group(2)!);
  final d = int.parse(dateMatch.group(3)!);
  final h = int.parse(timeMatch.group(1)!);
  final mi = int.parse(timeMatch.group(2)!);
  if (mo < 1 || mo > 12 || d < 1 || d > 31 || h < 0 || h > 23 || mi < 0 || mi > 59) return null;
  final result = DateTime(y, mo, d, h, mi);
  if (result.year != y || result.month != mo || result.day != d) return null;
  return result;
}

List<DateTime> reminderDates(String date, String time, [DateTime? now]) {
  final day = entryDateTime(date, time);
  if (day == null) return [];
  final twoDaysBefore = day.subtract(const Duration(days: 2));
  final cutoff = (now ?? DateTime.now()).add(const Duration(seconds: 30));
  return [twoDaysBefore, day].where((d) => d.isAfter(cutoff)).toList();
}

List<Map<String, dynamic>> upcomingOccurrences(
  Map<String, dynamic> entry,
  DateTime now,
  int count,
) {
  final recurrence = entry['recurrence'];
  if (count <= 0) return [];
  if (recurrence != 'monthly') {
    final at = entryDateTime(entry['date'] as String, entry['time'] as String);
    return at != null && at.isAfter(now) ? [entry] : [];
  }
  final anchor = parseDayKey(entry['date'] as String);
  if (anchor == null) return [];
  final result = <Map<String, dynamic>>[];
  var year = now.year;
  var month = now.month;
  if (year * 12 + month < absoluteMonth(anchor)) {
    year = anchor.year;
    month = anchor.month;
  }
  for (var i = 0; i < 240 && result.length < count; i++) {
    final key = monthlyOccurrenceKey(entry['date'] as String, year, month);
    if (key != null) {
      final candidate = {...entry, 'date': key};
      final at = entryDateTime(key, entry['time'] as String);
      if (at != null && at.isAfter(now)) result.add(candidate);
    }
    month++;
    if (month > 11) {
      month = 0;
      year++;
    }
  }
  return result;
}

String nextMonthlyStartKey(String dayKeyValue, String todayKey) {
  if (dayKeyValue.compareTo(todayKey) >= 0) return dayKeyValue;
  final target = parseDayKey(dayKeyValue);
  final today = parseDayKey(todayKey);
  if (target == null || today == null) return todayKey;
  final day = target.day;
  final thisMonth = DateTime(today.year, today.month, day < daysInMonth(today.year, today.month) ? day : daysInMonth(today.year, today.month));
  if (dayKey(thisMonth).compareTo(todayKey) >= 0) return dayKey(thisMonth);
  final nextYear = today.month == 11 ? today.year + 1 : today.year;
  final nextMonth = (today.month + 1) % 12;
  final maxDay = daysInMonth(nextYear, nextMonth);
  return dayKey(DateTime(nextYear, nextMonth, day < maxDay ? day : maxDay));
}
