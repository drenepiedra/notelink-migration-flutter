import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:notelink/core/calc_settings.dart';
import 'package:notelink/core/store.dart';
import 'package:notelink/main.dart';
import 'package:notelink/screens/home_screen.dart';
import 'package:notelink/screens/onboarding_screen.dart';

Future<AppStore> _start(WidgetTester tester, {String language = 'es', double fontScale = 1, Size? size}) async {
  await initializeDateFormatting('es');
  await initializeDateFormatting('en');
  SharedPreferences.setMockInitialValues({});
  final store = AppStore();
  await store.load();
  store.setLanguage(language);
  store.setNumberFormat(language == 'es' ? 'comma' : 'dot');
  store.setCurrency('USD');
  store.setFontScale(fontScale);
  tester.view.physicalSize = (size ?? const Size(390, 844)) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  addTearDown(CalcSettings.reset);
  await tester.pumpWidget(ChangeNotifierProvider.value(value: store, child: const NoteLinkApp()));
  await tester.pumpAndSettle();
  return store;
}

Future<void> _tap(WidgetTester tester, String text) async {
  final target = find.text(text).last;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

List<String> _texts(AppStore store) => store.activeNote!.lines.map((l) => l.text).toList();

void main() {
  testWidgets('the expense typed in the onboarding becomes the first note', (tester) async {
    final store = await _start(tester);
    expect(find.text('Escribe tus gastos como los dices.'), findsOneWidget);
    expect(find.text(r'$52,50'), findsOneWidget);

    await _tap(tester, 'Empezar');
    await tester.enterText(find.byType(TextField).last, 'almuerzo 12,50');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'taxi 8');
    await tester.pumpAndSettle();
    expect(find.text(r'$20,50'), findsOneWidget);

    await _tap(tester, 'Continuar');
    // Lines added by the scanner survive going back and editing.
    store.insertTextLine(store.activeNoteId, 'pan 2');
    await _tap(tester, 'Continuar');
    expect(find.text(r'$556,40'), findsOneWidget);
    await _tap(tester, r'$1.000');
    expect(store.monthlyBudget, 1000);
    await _tap(tester, r'$1.000');
    expect(store.monthlyBudget, isNull);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await _tap(tester, 'cine 2x10');
    for (var i = 0; i < 3; i++) {
      await _tap(tester, 'Continuar');
    }
    await _tap(tester, 'Noche');
    expect(store.colorTheme, 'noche');
    await _tap(tester, 'Ir a mi nota');

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(store.notes, hasLength(1));
    expect(_texts(store).skip(1), ['almuerzo 12,50', 'taxi 8', 'cine 2x10', 'pan 2', 'Total', '']);
    expect(find.text('Tu nota ya está lista'), findsOneWidget);
    await _tap(tester, 'Entendido');
    expect(find.text('Tu nota ya está lista'), findsNothing);
    expect(store.pendingTips, isNot(contains('firstNote')));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('skipping keeps the example note', (tester) async {
    final store = await _start(tester);
    await _tap(tester, 'Empezar');
    await _tap(tester, 'Saltar');
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(store.notes, hasLength(1));
    expect(_texts(store), contains('Total'));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('two expenses in one line are split', (tester) async {
    final store = await _start(tester);
    await _tap(tester, 'Empezar');
    await tester.enterText(find.byType(TextField).last, 'almuerzo 12 y taxi 8');
    await tester.pumpAndSettle();
    await _tap(tester, 'Saltar');
    expect(_texts(store).sublist(1, 3), ['almuerzo 12', 'taxi 8']);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('seeing it again never touches the existing notes', (tester) async {
    final store = await _start(tester);
    store.finishOnboarding();
    await tester.pumpAndSettle();
    final before = _texts(store);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
    navigator.push(MaterialPageRoute<void>(builder: (_) => const OnboardingScreen(replay: true)));
    await tester.pumpAndSettle();
    expect(find.text('Ya tengo una copia de seguridad'), findsNothing);
    await _tap(tester, 'Empezar');
    await _tap(tester, 'cine 2x10');
    await _tap(tester, 'Saltar');
    expect(find.byType(OnboardingScreen), findsNothing);
    expect(store.notes, hasLength(2));
    expect(store.notes.first.lines.map((l) => l.text), before);
    await tester.pump(const Duration(seconds: 1));
  });

  for (final language in ['es', 'en']) {
    testWidgets('fits a small phone with large text ($language)', (tester) async {
      await _start(tester, language: language, fontScale: 1.4, size: const Size(320, 568));
      final next = language == 'es' ? 'Continuar' : 'Continue';
      expect(tester.takeException(), isNull);
      await _tap(tester, language == 'es' ? 'Empezar' : 'Get started');
      tester.view.viewInsets = const FakeViewPadding(bottom: 260 * 3);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      for (var i = 0; i < 3; i++) {
        await _tap(tester, next);
        expect(tester.takeException(), isNull, reason: 'step ${i + 2}');
      }
      await _tap(tester, language == 'es' ? 'Ir a mi nota' : 'Go to my note');
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 1));
    });
  }

  testWidgets('examples use whole pesos where the currency has no cents', (tester) async {
    final store = await _start(tester);
    store.setCurrency('COP');
    await tester.pumpAndSettle();
    expect(find.text('almuerzo 12.500'), findsOneWidget);
    expect(find.textContaining('52.500'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });
}
