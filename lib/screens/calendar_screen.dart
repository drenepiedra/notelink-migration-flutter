import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/evaluator.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../core/subscriptions.dart';
import '../core/time_utils.dart';
import '../services/notifications.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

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

class SubscriptionIcon extends StatelessWidget {
  final String? presetId;
  final String? label;
  final double size;
  const SubscriptionIcon({super.key, this.presetId, this.label, this.size = 30});

  @override
  Widget build(BuildContext context) {
    final theme = AppTheme.of(context);
    final colors = theme.colors;
    final preset = subscriptionPreset(presetId);
    if (preset != null && preset.id != 'other') {
      return Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * 0.11),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(size * 0.28),
          border: Border.all(color: colors.border, width: 0.7),
        ),
        child: Image.asset(
          'assets/images/subscriptions/${preset.id}.png',
          width: size,
          height: size,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) => _FallbackIcon(
            preset: preset,
            label: label,
            size: size * 0.78,
            colors: colors,
          ),
        ),
      );
    }
    return _FallbackIcon(preset: preset, label: label, size: size, colors: colors);
  }
}

class _FallbackIcon extends StatelessWidget {
  final SubscriptionPreset? preset;
  final String? label;
  final double size;
  final AppColors colors;
  const _FallbackIcon({
    required this.preset,
    required this.label,
    required this.size,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final background = preset != null ? colorFromHex(preset!.color, fallback: colors.textSecondary) : colors.textSecondary;
    final foreground = preset?.foreground != null ? colorFromHex(preset!.foreground!) : Colors.white;
    final custom = preset?.id == 'other' && (label?.trim().isNotEmpty ?? false)
        ? label!.trim().substring(0, 1).toUpperCase()
        : '';
    final mark = custom.isNotEmpty ? custom : (preset?.mark ?? '+');
    final visibleMark = size < 22 && mark.length > 1 ? mark.substring(0, 1) : mark;
    final fontSize = visibleMark.length > 2
        ? size * 0.30
        : visibleMark.length > 1
            ? size * 0.36
            : size * 0.48;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(size * 0.3)),
      child: Text(
        visibleMark,
        maxLines: 1,
        style: TextStyle(
          fontFamily: 'Manrope',
          fontWeight: FontWeight.w800,
          fontSize: fontSize,
          letterSpacing: visibleMark.length > 1 ? -0.6 : 0,
          color: foreground,
        ),
      ),
    );
  }
}

Future<void> showCalendarEntryForm(
  BuildContext context, {
  required String date,
  CalendarEntry? entry,
}) {
  final store = context.read<AppStore>();
  final t = store.strings;
  final amount = TextEditingController(text: entry != null ? _amountText(entry.amount) : '');
  final label = TextEditingController(text: entry?.label ?? '');
  final timeParts = (entry?.time ?? '09:00').split(':');
  final hour = TextEditingController(text: timeParts.isNotEmpty ? timeParts[0] : '09');
  final minute = TextEditingController(text: timeParts.length > 1 ? timeParts[1] : '00');
  var kind = entry?.kind ?? 'expense';
  var notify = entry?.notify ?? false;
  String? permissionError;

  return showAppSheet(
    context,
    StatefulBuilder(
      builder: (context, setState) {
        final colors = AppTheme.of(context).colors;
        final parsed = double.tryParse(amount.text.replaceAll(',', '.'));
        final canSave = parsed != null && parsed > 0;
        final dateValue = parseDayKey(date) ?? DateTime.now();
        return SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 18,
              bottom: 20 + (MediaQuery.viewInsetsOf(context).bottom > 0 ? MediaQuery.viewInsetsOf(context).bottom : MediaQuery.paddingOf(context).bottom),
            ),
            child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SheetHeader(
                title: entry == null ? t.t('calendar.newEntry') : t.t('calendar.editTitle'),
                subtitle: dateLabelLong(dateValue, store.language),
                closeLabel: t.t('calendar.cancel'),
                onClose: () => Navigator.pop(context),
              ),
              const SizedBox(height: 4),
              _TypeSegment(
                left: t.t('calendar.entryExpense'),
                right: t.t('calendar.entryIncome'),
                leftSelected: kind == 'expense',
                onLeft: () => setState(() => kind = 'expense'),
                onRight: () => setState(() => kind = 'income'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: amount,
                autofocus: entry == null,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
                decoration: _fieldDecoration(colors, t.t('calendar.amountPlaceholder')),
                style: TextStyle(
                  fontFamily: 'JetBrainsMono',
                  fontWeight: FontWeight.w700,
                  fontSize: 22,
                  color: kind == 'income' ? colors.income : colors.accent,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: label,
                decoration: _fieldDecoration(colors, t.t('calendar.labelPlaceholder')),
                style: TextStyle(fontFamily: 'Manrope', fontSize: 16, color: colors.text),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.t('calendar.notifyLabel'),
                          style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 14, color: colors.text),
                        ),
                        Text(
                          t.t('calendar.notifyHint'),
                          style: TextStyle(fontFamily: 'Manrope', fontSize: 12, color: colors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  Switch.adaptive(
                    value: notify,
                    onChanged: (value) async {
                      if (!value) {
                        setState(() => notify = false);
                        return;
                      }
                      final granted = await NotificationService.requestPermission();
                      if (!context.mounted) return;
                      setState(() {
                        notify = granted;
                        permissionError = granted ? null : t.t('calendar.permissionDenied');
                      });
                    },
                  ),
                ],
              ),
              if (notify)
                Row(
                  children: [
                    Text(
                      t.t('calendar.timeLabel'),
                      style: TextStyle(fontFamily: 'Manrope', fontSize: 14, color: colors.textSecondary),
                    ),
                    const Spacer(),
                    _TimeInput(controller: hour, label: t.t('calendar.hourLabel')),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(':', style: TextStyle(fontFamily: 'JetBrainsMono', fontWeight: FontWeight.w700, color: colors.text)),
                    ),
                    _TimeInput(controller: minute, label: t.t('calendar.minuteLabel')),
                  ],
                ),
              if (permissionError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    permissionError!,
                    style: TextStyle(fontFamily: 'Manrope', fontSize: 12, color: colors.danger),
                  ),
                ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: PrimaryButton(
                      label: t.t('calendar.cancel'),
                      secondary: true,
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PrimaryButton(
                      label: entry == null ? t.t('calendar.save') : t.t('calendar.saveChanges'),
                      onPressed: !canSave ? null : () async {
                        final h = (int.tryParse(hour.text) ?? 0).clamp(0, 23);
                        final m = (int.tryParse(minute.text) ?? 0).clamp(0, 59);
                        final time = '${twoDigits(h)}:${twoDigits(m)}';
                        final cleanAmount = (parsed * 100).round() / 100;
                        final cleanLabel = label.text.trim();
                        CalendarEntry saved;
                        if (entry == null) {
                          final id = store.addCalendarEntry(
                            date: date,
                            kind: kind,
                            amount: cleanAmount,
                            label: cleanLabel,
                            time: time,
                            notify: notify,
                          );
                          saved = CalendarEntry(
                            id: id,
                            date: date,
                            kind: kind,
                            amount: cleanAmount,
                            label: cleanLabel,
                            time: time,
                            notify: notify,
                            createdAt: DateTime.now().millisecondsSinceEpoch,
                          );
                        } else {
                          saved = entry.copyWith(
                            date: date,
                            kind: kind,
                            amount: cleanAmount,
                            label: cleanLabel,
                            time: time,
                            notify: notify,
                          );
                          store.updateCalendarEntry(entry.id, saved);
                          await NotificationService.cancelEntry(entry.id);
                        }
                        await NotificationService.scheduleEntry(saved, store.strings);
                        if (context.mounted) Navigator.pop(context);
                      },
                    ),
                  ),
                ],
              ),
            ],
            ),
          ),
        );
      },
    ),
  );
}

Future<void> showSubscriptionForm(
  BuildContext context, {
  required String date,
  CalendarEntry? entry,
}) {
  final store = context.read<AppStore>();
  final t = store.strings;
  final amount = TextEditingController(text: entry != null ? _amountText(entry.amount) : '');
  final label = TextEditingController(text: entry?.label ?? '');
  final timeParts = (entry?.time ?? '09:00').split(':');
  final hour = TextEditingController(text: timeParts.isNotEmpty ? timeParts[0] : '09');
  final minute = TextEditingController(text: timeParts.length > 1 ? timeParts[1] : '00');
  String? service = entry?.serviceId;
  var notify = entry?.notify ?? false;
  String? permissionError;

  return showAppSheet(
    context,
    StatefulBuilder(
      builder: (context, setState) {
        final colors = AppTheme.of(context).colors;
        final parsed = double.tryParse(amount.text.replaceAll(',', '.'));
        final canSave = service != null && parsed != null && parsed > 0;
        final preset = subscriptionPreset(service);
        return SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 18,
              bottom: 20 + (MediaQuery.viewInsetsOf(context).bottom > 0 ? MediaQuery.viewInsetsOf(context).bottom : MediaQuery.paddingOf(context).bottom),
            ),
            child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SheetHeader(
                title: entry == null ? t.t('calendar.subscriptionTitle') : t.t('calendar.editSubscription'),
                subtitle: entry == null
                    ? '${dateLabelLong(parseDayKey(date) ?? DateTime.now(), store.language)} · ${t.t('calendar.monthly')}'
                    : t.t('calendar.monthly'),
                closeLabel: t.t('calendar.cancel'),
                onClose: () => Navigator.pop(context),
              ),
              const SizedBox(height: 4),
              SectionLabel(t.t('calendar.serviceLabel')),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 220),
                child: GridView.count(
                  crossAxisCount: 4,
                  shrinkWrap: true,
                  childAspectRatio: 1.0,
                  mainAxisSpacing: 2,
                  crossAxisSpacing: 2,
                  children: subscriptionPresets.map((p) {
                    final active = service == p.id;
                    final name = p.id == 'other' ? t.t('calendar.serviceOther') : p.name;
                    return InkWell(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          final previous = subscriptionPreset(service)?.name;
                          final wasAuto = label.text.trim().isEmpty || label.text == previous;
                          service = p.id;
                          if (p.id == 'other') {
                            if (wasAuto) label.text = '';
                          } else if (wasAuto) {
                            label.text = p.name;
                          }
                        });
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 2),
                        decoration: BoxDecoration(
                          color: active ? colors.accentSoft : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: active ? colors.accent : Colors.transparent),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SubscriptionIcon(presetId: p.id, label: p.id == 'other' ? label.text : null, size: 32),
                            const SizedBox(height: 4),
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: active ? 'Manrope' : 'Manrope',
                                fontWeight: active ? FontWeight.w700 : FontWeight.w400,
                                fontSize: 9,
                                color: active ? colors.accentSoftText : colors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: amount,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
                decoration: _fieldDecoration(colors, t.t('calendar.amountPlaceholder')),
                style: TextStyle(
                  fontFamily: 'JetBrainsMono',
                  fontWeight: FontWeight.w700,
                  fontSize: 22,
                  color: colors.accent,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: label,
                onChanged: (_) => setState(() {}),
                decoration: _fieldDecoration(colors, t.t('calendar.subscriptionLabelPlaceholder')),
                style: TextStyle(fontFamily: 'Manrope', fontSize: 16, color: colors.text),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.t('calendar.notifyLabel'),
                          style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 14, color: colors.text),
                        ),
                        Text(
                          t.t('calendar.notifyHint'),
                          style: TextStyle(fontFamily: 'Manrope', fontSize: 12, color: colors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  Switch.adaptive(
                    value: notify,
                    onChanged: (value) async {
                      if (!value) {
                        setState(() => notify = false);
                        return;
                      }
                      final granted = await NotificationService.requestPermission();
                      if (!context.mounted) return;
                      setState(() {
                        notify = granted;
                        permissionError = granted ? null : t.t('calendar.permissionDenied');
                      });
                    },
                  ),
                ],
              ),
              if (notify)
                Row(
                  children: [
                    Text(
                      t.t('calendar.timeLabel'),
                      style: TextStyle(fontFamily: 'Manrope', fontSize: 14, color: colors.textSecondary),
                    ),
                    const Spacer(),
                    _TimeInput(controller: hour, label: t.t('calendar.hourLabel')),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(':', style: TextStyle(fontFamily: 'JetBrainsMono', fontWeight: FontWeight.w700, color: colors.text)),
                    ),
                    _TimeInput(controller: minute, label: t.t('calendar.minuteLabel')),
                  ],
                ),
              if (permissionError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    permissionError!,
                    style: TextStyle(fontFamily: 'Manrope', fontSize: 12, color: colors.danger),
                  ),
                ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: PrimaryButton(
                      label: t.t('calendar.cancel'),
                      secondary: true,
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PrimaryButton(
                      label: entry == null ? t.t('calendar.save') : t.t('calendar.saveChanges'),
                      onPressed: !canSave ? null : () async {
                        final h = (int.tryParse(hour.text) ?? 0).clamp(0, 23);
                        final m = (int.tryParse(minute.text) ?? 0).clamp(0, 59);
                        final time = '${twoDigits(h)}:${twoDigits(m)}';
                        final cleanAmount = (parsed * 100).round() / 100;
                        final cleanLabel = label.text.trim().isEmpty
                            ? (preset?.name ?? t.t('calendar.subscriptionFallback'))
                            : label.text.trim();
                        CalendarEntry saved;
                        if (entry == null) {
                          final id = store.addCalendarEntry(
                            date: date,
                            kind: 'expense',
                            amount: cleanAmount,
                            label: cleanLabel,
                            time: time,
                            notify: notify,
                            serviceId: service,
                            recurrence: 'monthly',
                          );
                          saved = CalendarEntry(
                            id: id,
                            date: date,
                            kind: 'expense',
                            amount: cleanAmount,
                            label: cleanLabel,
                            time: time,
                            notify: notify,
                            serviceId: service,
                            recurrence: 'monthly',
                            createdAt: DateTime.now().millisecondsSinceEpoch,
                          );
                        } else {
                          saved = entry.copyWith(
                            date: date,
                            kind: 'expense',
                            amount: cleanAmount,
                            label: cleanLabel,
                            time: time,
                            notify: notify,
                            serviceId: service,
                            recurrence: 'monthly',
                          );
                          store.updateCalendarEntry(entry.id, saved);
                          await NotificationService.cancelEntry(entry.id);
                        }
                        await NotificationService.scheduleEntry(saved, store.strings);
                        if (context.mounted) Navigator.pop(context);
                      },
                    ),
                  ),
                ],
              ),
            ],
            ),
          ),
        );
      },
    ),
  );
}

String _amountText(double value) =>
    value == value.truncateToDouble() ? value.toInt().toString() : value.toStringAsFixed(2);

InputDecoration _fieldDecoration(AppColors colors, String hint) => InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(fontFamily: 'Manrope', color: colors.textSecondary),
      filled: true,
      fillColor: colors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colors.accent, width: 1.4),
      ),
    );

class _TypeSegment extends StatelessWidget {
  final String left;
  final String right;
  final bool leftSelected;
  final VoidCallback onLeft;
  final VoidCallback onRight;
  const _TypeSegment({
    required this.left,
    required this.right,
    required this.leftSelected,
    required this.onLeft,
    required this.onRight,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: colors.surface, borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: onLeft,
              child: Container(
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: leftSelected ? colors.accent : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  left,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: leftSelected ? colors.white : colors.textSecondary,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: InkWell(
              onTap: onRight,
              child: Container(
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: !leftSelected ? colors.income : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  right,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: !leftSelected ? colors.white : colors.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimeInput extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  const _TimeInput({required this.controller, required this.label});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return SizedBox(
      width: 54,
      child: TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        maxLength: 2,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          counterText: '',
          filled: true,
          fillColor: colors.surface,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
        ),
        style: TextStyle(fontFamily: 'JetBrainsMono', fontWeight: FontWeight.w700, fontSize: 16, color: colors.text),
      ),
    );
  }
}
