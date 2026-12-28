import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:notelink/core/calc_settings.dart';
import 'package:notelink/core/categories.dart';
import 'package:notelink/core/currency.dart';
import 'package:notelink/core/evaluator.dart';
import 'package:notelink/core/expense_summary.dart';
import 'package:notelink/core/goals.dart';
import 'package:notelink/core/models.dart';
import 'package:notelink/core/note_calc.dart';
import 'package:notelink/core/store.dart';
import 'package:notelink/main.dart';
import 'package:notelink/services/backup_service.dart';
import 'package:notelink/services/home_widget.dart';
import 'package:notelink/theme/app_theme.dart';
import 'package:notelink/widgets/common.dart';
import 'package:notelink/widgets/settings_sheet.dart';

Note note(String id, List<String> lines, {DateTime? at}) {
  final ms = (at ?? DateTime.now()).millisecondsSinceEpoch;
  return Note(id: id, name: lines.first, createdAt: ms, lines: [
    for (final (i, text) in lines.indexed)
      NoteLine(id: '$id-$i', kind: LineKind.text, text: text, createdAt: ms),
  ]);
}

Future<AppStore> spanishStore() async {
  await initializeDateFormatting('es');
  SharedPreferences.setMockInitialValues({});
  final store = AppStore();
  await store.load();
  store.setLanguage('es');
  store.setCurrency('USD');
  store.setNumberFormat('comma');
  store.hasSeenOnboarding = true;
  return store;
}

void use(AppStore store, List<Note> notes) {
  store.notes = notes;
  store.activeNoteId = store.selectedTab = notes.first.id;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(CalcSettings.reset);

  group('savings goals', () {
    test('a goal is a plan: it changes no total', () {
      final calc = computeNote(note('a', ['Diciembre', 'sueldo 1000', 'meta viaje 500', 'pan 10', 'Total']), {});
      expect(calc.goals[2]!.key, 'viaje');
      expect(calc.goals[2]!.target, 500);
      expect(calc.spent, 10);
      expect(calc.balance, 990);
      expect(lineDisplay(calc, 2, true).value, r'$500.00');
      final items = collectExpenses([note('a', ['Diciembre', 'meta viaje 500', 'pan 10'])], {});
      expect(items.map((i) => i.text), ['pan 10']);
    });

    test('goals are read freely, but not everything called meta is one', () {
      expect(parseGoal('Meta de ahorro para el viaje 2 mil')!.target, 2000);
      expect(parseGoal('Meta de ahorro para el viaje 2 mil')!.key, 'viaje');
      expect(parseGoal('goal trip 500')!.key, 'trip');
      expect(parseGoal('meta 300')!.key, '');
      expect(parseGoal('meta ads 200'), isNull);
      expect(parseGoal('meta viaje'), isNull);
      expect(parseGoal('metal 20'), isNull);
    });

    test('savings of every note add up in the goal they name', () {
      final progress = SavingsProgress.of([
        note('a', ['Diciembre', 'meta viaje 500', 'ahorro viaje 50', 'ahorro para el viaje 30,50', 'ahorro moto 99']),
        note('b', ['Noviembre', 'ahorré 20 para viaje', 'ahorro viaje playa 40', 'meta viaje playa 900', 'viaje 70']),
      ]);
      expect(progress.savedFor(parseGoal('meta viaje 500')!), 100.5);
      expect(progress.savedFor(parseGoal('meta viaje playa 900')!), 40);
      expect(progress.savedFor(parseGoal('meta moto 900')!), 0);
    });

    testWidgets('the note shows the progress', (tester) async {
      final store = await spanishStore();
      use(store, [note('a', ['Diciembre', 'meta viaje 500', 'ahorro viaje 125', 'Total'])]);
      await tester.pumpWidget(ChangeNotifierProvider.value(value: store, child: const NoteLinkApp()));
      await tester.pumpAndSettle();
      expect(find.text('25 %'), findsOneWidget);
      expect(find.text(r'$125,00 ahorrados · faltan $375,00'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 300));
    });
  });

  group('learned categories', () {
    test('the word that is remembered says what the expense was', () {
      expect(categoryKeyFor('uber 12'), 'uber');
      expect(categoryKeyFor('pagué uber 12'), 'uber');
      expect(categoryKeyFor('pagué al carpintero 80'), 'carpintero');
      expect(categoryKeyFor('gasté 20 en crema'), 'crema');
      expect(categoryKeyFor('almuerzo trabajo 9', overrides: {'trabajo': 'other'}), 'trabajo');
      expect(categoryKeyFor('12'), isNull);
    });

    test('the most specific correction wins', () {
      const learned = {'uber': 'fun', 'uber eats': 'food'};
      expect(categorize('uber eats 20', overrides: learned).id, 'food');
      expect(categorize('uber 20', overrides: learned).id, 'fun');
    });
  });

  group('comparing months', () {
    final notes = [
      note('n', ['Noviembre', 'almuerzo 100'], at: DateTime(2026, 11, 5)),
      note('m', ['Noviembre 2', 'almuerzo 900', 'uber 10'], at: DateTime(2026, 11, 28)),
      note('d', ['Diciembre', 'almuerzo 115', 'uber 4'], at: DateTime(2026, 12, 6)),
    ];
    final items = collectExpenses(notes, {}, now: DateTime(2026, 12, 10));

    test('a month that is not over is compared over the same days', () {
      final s = summarizeMonth(items, year: 2026, month: 12, throughDay: 10);
      expect(s.previousSpent, 1010);
      expect(s.comparablePrevious, 100);
      expect(s.changeVsPrevious, closeTo(0.19, 0.001));
      expect(s.biggestChange!.category.id, 'food');
      expect(s.biggestChange!.changeVsPrevious, closeTo(0.15, 0.001));
      expect(s.categories.firstWhere((c) => c.category.id == 'transport').changeVsPrevious, isNull);
    });

    test('a finished month is compared whole', () {
      final s = summarizeMonth(items, year: 2026, month: 12);
      expect(s.biggestChange!.changeVsPrevious, closeTo(-0.885, 0.001));
    });
  });

  group('home screen widget', () {
    test('sends today, the coming days and the month', () async {
      final store = await spanishStore();
      final now = DateTime(2026, 12, 23, 15);
      use(store, [
        note('a', ['Diciembre', 'pan 10', '24/12/2026 cine 5', 'sueldo 900'], at: now),
        note('b', ['Antes', 'taxi 7'], at: DateTime(2026, 12, 2)),
      ]);
      store.setShowCents(true);
      final data = HomeWidgetService.payload(store, now: now);
      expect(data['days'], {'2026-12-23': r'$10,00', '2026-12-24': r'$5,00'});
      expect(data['months'], {'2026-12': r'$22,00'});
      expect(data['zero'], r'$0,00');
      expect(data['spentToday'], 'Gastado hoy');
      await store.flush();
      store.dispose();
    });

    test('an expense written on it reaches the note once, before the total', () async {
      final store = await spanishStore();
      use(store, [note('a', ['Diciembre', 'pan 10', 'Total'])]);
      for (var i = 0; i < 2; i++) {
        store.addWidgetExpense(id: 'w1', text: 'almuerzo 12 y taxi 8', createdAt: 1000);
      }
      expect(store.notes.first.lines.map((l) => l.text), ['Diciembre', 'pan 10', 'almuerzo 12', 'taxi 8', 'Total']);
      expect(store.notes.first.lines[2].createdAt, 1000);
      store.dispose();
    });
  });

  group('currencies', () {
    test('Cuban peso', () {
      CalcSettings.language = 'es';
      expect(detectCurrency('pan 50 cup'), 'CUP');
      expect(detectCurrency('pan 50 CUP'), 'CUP');
      expect(evaluateLine('pan 50 cup'), 50);
      expect(currencyOfCountry('CU'), 'CUP');
      expect(formatCurrency(50, 'CUP'), r'CU$50.00');
      expect(detectCurrency(r'pan CU$50'), 'CUP');
      CalcSettings.language = 'en';
      expect(detectCurrency('tea cup 5'), isNull);
      expect(detectCurrency('bread 50 CUP'), 'CUP');
    });

    test('every currency has its flag', () {
      for (final info in currencies.values) {
        expect(File('assets/flags/${info.country}.svg').existsSync(), isTrue, reason: info.code);
      }
    });

    testWidgets('the picker shows flags', (tester) async {
      final store = await spanishStore();
      await tester.pumpWidget(ChangeNotifierProvider.value(value: store, child: const NoteLinkApp()));
      await tester.pumpAndSettle();
      unawaited(showCurrencyPicker(tester.element(find.byType(Scaffold).first), store));
      await tester.pumpAndSettle();
      expect(find.byType(CurrencyFlag), findsWidgets);
      await tester.scrollUntilVisible(find.textContaining('CUP'), 200, scrollable: find.byType(Scrollable).last);
      await tester.tap(find.textContaining('CUP'));
      await tester.pumpAndSettle();
      expect(store.currency, 'CUP');
      await tester.pump(const Duration(milliseconds: 300));
    });
  });

  test('themes of older versions move to the closest one', () {
    expect(currentThemeId('ocean'), 'noche');
    expect(currentThemeId('sepia'), 'ambar');
    expect(currentThemeId('lila'), 'lila');
    expect(currentThemeId('nope'), 'auto');
  });

  test('restoring a backup keeps the reminder of this device', () async {
    final store = await spanishStore();
    final backup = serializeBackup(store);
    store.setDailyReminder(true, time: '21:30');
    store.replaceAll(parseBackup(backup));
    expect(store.dailyReminder, isTrue);
    expect(store.dailyReminderTime, '21:30');
    store.dispose();
  });

  testWidgets('income amounts have a green badge; settings have no color selector', (tester) async {
    final store = await spanishStore();
    use(store, [note('a', ['Diciembre', 'sueldo 900', 'pan 10'])]);
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChangeNotifierProvider.value(value: store, child: const NoteLinkApp()));
    for (final style in ['classic', 'pro']) {
      store.setAppearance(style);
      await tester.pumpAndSettle();
      Color? badgeOf(String amount) {
        final box = tester.widget<Container>(find.ancestor(of: find.text(amount), matching: find.byType(Container)).first);
        return (box.decoration as BoxDecoration?)?.color;
      }

      expect(badgeOf(r'$900,00').toString(), incomeBadge(lightColors, false).toString());
      expect(badgeOf(r'$10,00'), isNull);
    }
    await tester.tap(find.byIcon(Icons.more_vert).first);
    await tester.pumpAndSettle();
    expect(find.text('Recordatorio diario'), findsOneWidget);
    expect(find.text('Ámbar'), findsNothing);
    await tester.pump(const Duration(milliseconds: 300));
  });
}
