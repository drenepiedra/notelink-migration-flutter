import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/services.dart';

import '../core/evaluator.dart';
import '../core/expense_summary.dart';
import '../core/store.dart';
import '../theme/app_theme.dart';

/// Android home screen widget: what was spent today and a button to write an
/// expense without opening the app.
///
/// The widget cannot read notes, so it shows the texts sent from here. What is
/// written on it waits in an inbox on the Android side until the app takes it:
/// only the app ever writes the notes, so the two can never overwrite each
/// other.
class HomeWidgetService {
  static const MethodChannel _channel = MethodChannel('notelink/widget');
  static final bool _available = Platform.isAndroid;

  static Timer? _debounce;

  /// Keeps the widget up to date while the app is open.
  static void attach(AppStore store) {
    if (!_available) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'inbox') await receive(store);
    });
    store.addListener(() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(seconds: 1), () => push(store));
    });
    unawaited(receive(store));
  }

  /// Adds to the notes what was written on the widget. The inbox is emptied
  /// only after the notes are saved.
  static Future<void> receive(AppStore store) async {
    if (!_available) return;
    if (store.hasSeenOnboarding) {
      final ids = await _addInbox(store);
      if (ids.isNotEmpty) {
        await store.flush();
        await _invoke('ack', ids);
      }
    }
    await push(store);
  }

  /// Redraws the widget when the app is closed, counting what is waiting in
  /// the inbox. The notes are not saved here.
  static Future<void> refreshInBackground() async {
    final store = AppStore();
    try {
      await store.load(readOnly: true);
      await _addInbox(store, save: false);
      await push(store);
    } finally {
      await _invoke('done');
    }
  }

  static Future<List<String>> _addInbox(AppStore store, {bool save = true}) async {
    final items = await _invoke('peek');
    final ids = <String>[];
    if (items is! List) return ids;
    for (final item in items.whereType<Map>()) {
      final id = item['id'].toString();
      store.addWidgetExpense(
        id: id,
        text: item['text'].toString(),
        createdAt: (item['at'] as num).toInt(),
        save: save,
      );
      ids.add(id);
    }
    return ids;
  }

  static Future<void> push(AppStore store) async {
    _debounce?.cancel();
    await _invoke('update', payload(store));
  }

  /// Asks the launcher to add the widget. False when it cannot.
  static Future<bool> requestPin() async => await _invoke('pin') == true;

  static Future<dynamic> _invoke(String method, [Object? arguments]) async {
    if (!_available) return null;
    try {
      return await _channel.invokeMethod<dynamic>(method, arguments);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Texts and colors of the widget. Days and months from today on are sent
  /// apart, so the widget is right after midnight with the app closed.
  static Map<String, Object> payload(AppStore store, {DateTime? now}) {
    final today = now ?? DateTime.now();
    final start = DateTime(today.year, today.month, today.day);
    final code = store.effectiveCurrency;
    final days = <String, double>{};
    final months = <String, double>{};
    if (store.hasSeenOnboarding) {
      final items = collectExpenses(
        store.notes,
        {for (final l in store.links) l.id: l},
        overrides: store.categoryOverrides,
        now: now,
      );
      for (final item in items) {
        if (item.income || item.currency.toUpperCase() != code) continue;
        final d = item.date;
        final month = '${d.year}-${_two(d.month)}';
        if (!DateTime(d.year, d.month).isBefore(DateTime(today.year, today.month))) {
          months.update(month, (v) => v + item.amount, ifAbsent: () => item.amount);
        }
        if (!d.isBefore(start)) {
          days.update('$month-${_two(d.day)}', (v) => v + item.amount, ifAbsent: () => item.amount);
        }
      }
    }
    Map<String, String> money(Map<String, double> values) =>
        values.map((k, v) => MapEntry(k, formatCurrency(v, code, store.showCents)));
    final t = store.strings;
    final palette = getPalette(store.colorTheme);
    final colors = palette?.colors ?? (store.darkMode ? darkColors : lightColors);
    return {
      'days': money(days),
      'months': money(months),
      'zero': formatCurrency(0, code, store.showCents),
      'language': store.language,
      'spentToday': t.t('widget.spentToday'),
      'add': t.t('money.quickAdd'),
      'hint': t.t('widget.hint'),
      'save': t.t('common.save'),
      'cancel': t.t('common.cancel'),
      'saved': t.t('widget.saved'),
      'target': t.t('widget.target', {'note': store.activeNote?.name ?? ''}),
      'bg': colors.bg.toARGB32(),
      'field': colors.surface.toARGB32(),
      'text': colors.text.toARGB32(),
      'secondary': colors.textSecondary.toARGB32(),
      'accent': colors.accent.toARGB32(),
      'onAccent': onAccent(colors).toARGB32(),
    };
  }

  static String _two(int v) => v.toString().padLeft(2, '0');
}
