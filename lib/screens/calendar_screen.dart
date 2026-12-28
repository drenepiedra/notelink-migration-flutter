import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../core/evaluator.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../core/subscriptions.dart';
import '../core/time_utils.dart';
import '../services/notifications.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

part 'calendar_forms.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime _current = DateTime.now();
  String _selectedKey = dayKey(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final t = store.strings;
    final colors = AppTheme.of(context).colors;
    final todayKey = dayKey(DateTime.now());
    final days = _monthDays(_current);
    final firstKey = dayKey(days.first);
    final lastKey = dayKey(days.last);
    final entriesByDate = _entriesForRange(store.calendarEntries, firstKey, lastKey);

    final notesByDate = <String, List<Note>>{};
    for (final note in store.notes) {
      final key = dayKey(DateTime.fromMillisecondsSinceEpoch(note.createdAt));
      notesByDate.putIfAbsent(key, () => []).add(note);
    }

    final selectedEntries = entriesByDate[_selectedKey] ?? const <CalendarEntry>[];
    final selectedNotes = notesByDate[_selectedKey] ?? const <Note>[];
    final canEditSelected = _selectedKey.compareTo(todayKey) >= 0;
    final selectedIsFuture = _selectedKey.compareTo(todayKey) > 0;
    final selectedDate = parseDayKey(_selectedKey) ?? DateTime.now();
    final dayLabel = _selectedKey == todayKey
        ? t.t('calendar.today')
        : dateLabelLong(selectedDate, store.language);
    final weekdays = store.language == 'es'
        ? const ['L', 'M', 'X', 'J', 'V', 'S', 'D']
        : const ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.chevron_left, size: 24, color: colors.text),
          tooltip: t.t('a11y.back'),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          t.t('calendar.title'),
          style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w800, fontSize: 18, color: colors.text),
        ),
        centerTitle: true,
        backgroundColor: colors.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                IconButton(
                  onPressed: () => setState(() => _current = DateTime(_current.year, _current.month - 1, 1)),
                  icon: Icon(Icons.chevron_left, size: 20, color: colors.textSecondary),
                ),
                Expanded(
                  child: Text(
                    monthLabel(_current, store.language),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      color: colors.text,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => setState(() => _current = DateTime(_current.year, _current.month + 1, 1)),
                  icon: Icon(Icons.chevron_right, size: 20, color: colors.textSecondary),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                for (final w in weekdays)
                  Expanded(
                    child: Text(
                      w,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontFamily: 'Manrope', fontSize: 12, color: colors.textSecondary),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final cellWidth = constraints.maxWidth / 7;
                return Wrap(
                  children: days.map((date) {
                    final key = dayKey(date);
                    final inMonth = date.month == _current.month;
                    final isPast = key.compareTo(todayKey) < 0;
                    final isToday = key == todayKey;
                    final isSelected = key == _selectedKey && !isPast;
                    final hasNotes = notesByDate.containsKey(key);
                    final dayEntries = entriesByDate[key] ?? const <CalendarEntry>[];
                    final subscriptions = dayEntries.where((e) => e.serviceId != null).take(2).toList();
                    final showDot = hasNotes || dayEntries.any((e) => e.serviceId == null);
                    final entryDotColor = dayEntries.any((e) => e.kind == 'income') ? colors.income : colors.danger;
                    return SizedBox(
                      width: cellWidth,
                      height: 48,
                      child: InkWell(
                        onTap: isPast ? null : () => setState(() => _selectedKey = key),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 1, horizontal: 2),
                          decoration: BoxDecoration(
                            color: isSelected ? colors.accent : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                            border: isToday && !isSelected
                                ? Border.all(color: colors.accent)
                                : null,
                          ),
                          child: Opacity(
                            opacity: isPast ? 0.32 : (inMonth ? 1 : 0.6),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  '${date.day}',
                                  style: TextStyle(
                                    fontFamily: 'Manrope',
                                    fontWeight: isSelected || isToday ? FontWeight.w700 : FontWeight.w400,
                                    fontSize: 15,
                                    color: isSelected
                                        ? colors.white
                                        : isToday
                                            ? colors.accent
                                            : (inMonth ? colors.text : colors.textSecondary),
                                  ),
                                ),
                                SizedBox(
                                  height: 14,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      ...subscriptions.map((entry) => Padding(
                                            padding: const EdgeInsets.only(right: 2),
                                            child: SubscriptionIcon(
                                              presetId: entry.serviceId,
                                              label: entry.label,
                                              size: 12,
                                            ),
                                          )),
                                      if (showDot)
                                        Container(
                                          width: 5,
                                          height: 5,
                                          decoration: BoxDecoration(
                                            color: isSelected
                                                ? colors.white
                                                : hasNotes
                                                    ? colors.accent
                                                    : entryDotColor,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ),
          Container(height: 1, color: colors.divider, margin: const EdgeInsets.fromLTRB(16, 10, 16, 0)),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    dayLabel,
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: colors.text,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () {
                    final date = _selectedKey.compareTo(todayKey) >= 0
                        ? _selectedKey
                        : nextMonthlyStartKey(_selectedKey, todayKey);
                    showSubscriptionForm(context, date: date);
                  },
                  icon: Icon(Icons.repeat, size: 15, color: colors.accent),
                  label: Text(
                    t.t('calendar.subscriptions'),
                    style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 12, color: colors.accentSoftText),
                  ),
                  style: TextButton.styleFrom(
                    backgroundColor: colors.accentSoft,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    minimumSize: const Size(0, 34),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                if (canEditSelected)
                  IconButton(
                    tooltip: t.t('calendar.addEntry'),
                    icon: Icon(Icons.add, size: 22, color: colors.accent),
                    onPressed: () => showCalendarEntryForm(context, date: _selectedKey),
                  ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.only(bottom: 24 + MediaQuery.paddingOf(context).bottom),
              children: [
                if (selectedEntries.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      t.t('calendar.entriesTitle').toUpperCase(),
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                        letterSpacing: 0.4,
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...selectedEntries.map((entry) => _EntryRow(entry: entry)),
                  const SizedBox(height: 16),
                ] else if (canEditSelected)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      t.t('calendar.entriesEmpty'),
                      style: TextStyle(fontFamily: 'Manrope', fontSize: 13, color: colors.textSecondary),
                    ),
                  ),
                if (selectedNotes.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      t.t('calendar.notesTitle').toUpperCase(),
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                        letterSpacing: 0.4,
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...selectedNotes.map((note) => InkWell(
                        onTap: () {
                          store.selectTab(note.id);
                          Navigator.pop(context);
                        },
                        child: Container(
                          height: 48,
                          margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: colors.card,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: colors.divider),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(color: colors.accent, shape: BoxShape.circle),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  note.name.isEmpty ? t.t('note.untitled') : note.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontFamily: 'Manrope', fontSize: 15, color: colors.text),
                                ),
                              ),
                              Icon(Icons.chevron_right, size: 18, color: colors.textSecondary),
                            ],
                          ),
                        ),
                      )),
                ] else if (!selectedIsFuture && selectedEntries.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Text(
                      t.t('calendar.empty'),
                      style: TextStyle(fontFamily: 'Manrope', fontSize: 13, color: colors.textSecondary),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

List<DateTime> _monthDays(DateTime current) {
  final first = DateTime(current.year, current.month, 1);
  final last = DateTime(current.year, current.month + 1, 0);
  final days = <DateTime>[];
  final offset = (first.weekday - 1) % 7;
  for (var i = offset - 1; i >= 0; i--) {
    days.add(DateTime(first.year, first.month, -i));
  }
  for (var day = 1; day <= last.day; day++) {
    days.add(DateTime(current.year, current.month, day));
  }
  while (days.length % 7 != 0) {
    final lastDay = days.last;
    days.add(DateTime(lastDay.year, lastDay.month, lastDay.day + 1));
  }
  return days;
}

Map<String, List<CalendarEntry>> _entriesForRange(
  List<CalendarEntry> entries,
  String startKey,
  String endKey,
) {
  final map = <String, List<CalendarEntry>>{};
  final start = parseDayKey(startKey);
  final end = parseDayKey(endKey);
  if (start == null || end == null || startKey.compareTo(endKey) > 0) return map;
  final startMonth = absoluteMonth(start);
  final endMonth = absoluteMonth(end);
  for (final entry in entries) {
    final anchor = parseDayKey(entry.date);
    if (anchor == null) continue;
    if (entry.recurrence == 'monthly') {
      final from = startMonth > absoluteMonth(anchor) ? startMonth : absoluteMonth(anchor);
      for (var index = from; index <= endMonth; index++) {
        final year = index ~/ 12;
        final month = index % 12;
        final key = monthlyOccurrenceKey(entry.date, year, month);
        if (key != null && key.compareTo(startKey) >= 0 && key.compareTo(endKey) <= 0) {
          map.putIfAbsent(key, () => []).add(entry);
        }
      }
    } else if (entry.date.compareTo(startKey) >= 0 && entry.date.compareTo(endKey) <= 0) {
      map.putIfAbsent(entry.date, () => []).add(entry);
    }
  }
  for (final list in map.values) {
    list.sort((a, b) => a.time.compareTo(b.time));
  }
  return map;
}

class _EntryRow extends StatelessWidget {
  final CalendarEntry entry;
  const _EntryRow({required this.entry});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final t = store.strings;
    final colors = AppTheme.of(context).colors;
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      padding: const EdgeInsets.only(left: 14, right: 2),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.divider),
      ),
      child: Row(
        children: [
          if (entry.serviceId != null)
            SubscriptionIcon(presetId: entry.serviceId, label: entry.label, size: 30)
          else
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: entry.kind == 'income' ? colors.income : colors.danger,
                shape: BoxShape.circle,
              ),
            ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  entry.label.isNotEmpty
                      ? entry.label
                      : (entry.kind == 'income' ? t.t('calendar.entryIncome') : t.t('calendar.entryExpense')),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontFamily: 'Manrope', fontSize: 15, color: colors.text),
                ),
                Row(
                  children: [
                    Text(
                      '${entry.time}${entry.recurrence == 'monthly' ? ' · ${t.t('calendar.monthly')}' : ''}',
                      style: TextStyle(fontFamily: 'Manrope', fontSize: 12, color: colors.textSecondary),
                    ),
                    if (entry.notify) ...[
                      const SizedBox(width: 5),
                      Icon(Icons.notifications_none, size: 12, color: colors.textSecondary),
                    ],
                  ],
                ),
              ],
            ),
          ),
          Text(
            '${entry.kind == 'income' ? '+' : '−'}${formatCurrency(entry.amount, null, store.showCents)}',
            style: TextStyle(
              fontFamily: 'JetBrainsMono',
              fontWeight: FontWeight.w700,
              fontSize: 14,
              color: entry.kind == 'income' ? colors.income : colors.totalDot,
            ),
          ),
          IconButton(
            tooltip: t.t('calendar.editEntry'),
            icon: Icon(Icons.edit_outlined, size: 17, color: colors.textSecondary),
            onPressed: () {
              if (entry.serviceId != null) {
                showSubscriptionForm(context, date: entry.date, entry: entry);
              } else {
                showCalendarEntryForm(context, date: entry.date, entry: entry);
              }
            },
          ),
          IconButton(
            tooltip: t.t('calendar.deleteEntry'),
            icon: Icon(Icons.delete_outline, size: 17, color: colors.danger),
            onPressed: () {
              store.deleteCalendarEntry(entry.id);
              NotificationService.cancelEntry(entry.id);
            },
          ),
        ],
      ),
    );
  }
}

/// App-icon style tile with the service's real brand glyph. Logos are bundled
/// vector files so they render offline at any size.
class SubscriptionIcon extends StatelessWidget {
  final String? presetId;
  final double size;
  final String? label;
  const SubscriptionIcon({super.key, this.presetId, this.size = 30, this.label});

  @override
  Widget build(BuildContext context) {
    final theme = AppTheme.of(context);
    final colors = theme.colors;
    final preset = subscriptionPreset(presetId);
    if (preset == null || preset.id == 'other') {
      final custom = (label ?? '').trim();
      final mark = custom.isNotEmpty ? custom.substring(0, 1).toUpperCase() : (preset?.mark ?? '+');
      final background = preset != null ? colorFromHex(preset.color) : colors.textSecondary;
      final foreground = preset?.foreground != null ? colorFromHex(preset!.foreground!) : Colors.white;
      return Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(size * 0.3)),
        child: Text(
          mark,
          maxLines: 1,
          style: TextStyle(
            fontFamily: 'Manrope',
            fontWeight: FontWeight.w800,
            fontSize: size * 0.44,
            color: foreground,
          ),
        ),
      );
    }
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(
          color: theme.dark ? Colors.black.withValues(alpha: 0.18) : colors.border.withValues(alpha: 0.7),
          width: 0.8,
        ),
      ),
      child: SvgPicture.asset(
        'assets/logos/${preset.id}.svg',
        fit: BoxFit.contain,
        theme: const SvgTheme(currentColor: Color(0xFF1F2328)),
        placeholderBuilder: (_) => const SizedBox.shrink(),
      ),
    );
  }
}
