part of 'calendar_screen.dart';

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
              bottom: 20 + MediaQuery.viewInsetsOf(context).bottom,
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
              bottom: 20 + MediaQuery.viewInsetsOf(context).bottom,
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
                            SubscriptionIcon(presetId: p.id, size: 32),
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
