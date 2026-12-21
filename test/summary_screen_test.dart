import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:notelink/core/calc_settings.dart';
import 'package:notelink/core/models.dart';
import 'package:notelink/core/store.dart';
import 'package:notelink/main.dart';
import 'package:notelink/screens/summary_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<AppStore> spanishStore() async {
    await initializeDateFormatting('es');
    SharedPreferences.setMockInitialValues({});
    final store = AppStore();
    await store.load();
    store.setLanguage('es');
    store.setCurrency('COP');
    store.setNumberFormat('comma');
    store.hasSeenOnboarding = true;
    final now = DateTime.now().millisecondsSinceEpoch;
    store.addNote(name: 'Diciembre', lines: [
      NoteLine(id: 'a0', kind: LineKind.text, text: 'Diciembre', createdAt: now),
      NoteLine(id: 'a1', kind: LineKind.text, text: 'almuerzo 12.500', createdAt: now),
      NoteLine(id: 'a2', kind: LineKind.text, text: 'uber 8 mil', createdAt: now),
      NoteLine(id: 'a3', kind: LineKind.text, text: 'sueldo 2.000.000', createdAt: now),
      NoteLine(id: 'a4', kind: LineKind.text, text: 'algo raro sin plata 12 y pico de', createdAt: now),
    ]);
    return store;
  }

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  tearDown(CalcSettings.reset);

  testWidgets('note shows amounts in the user format with categories', (tester) async {
    final store = await spanishStore();
    phone(tester);
    await tester.pumpWidget(ChangeNotifierProvider.value(value: store, child: const NoteLinkApp()));
    await tester.pumpAndSettle();
    expect(find.text(r'$12.500'), findsOneWidget);
    expect(find.text(r'$8.000'), findsOneWidget);
    expect(find.text('🍽️'), findsOneWidget);
    expect(find.text('🚕'), findsOneWidget);

    await tester.tap(find.text(r'$8.000'));
    await tester.pumpAndSettle();
    expect(find.text('Lo que entendió NoteLink'), findsOneWidget);
    expect(find.textContaining('Transporte'), findsOneWidget);
  });

  testWidgets('summary screen groups the month', (tester) async {
    final store = await spanishStore();
    phone(tester);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: store,
      child: const NoteLinkApp(),
    ));
    await tester.pumpAndSettle();
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(MaterialPageRoute(builder: (_) => const SummaryScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Resumen del mes'), findsOneWidget);
    expect(find.text('Comida'), findsOneWidget);
    expect(find.text('Transporte'), findsOneWidget);
    // Spent: seed example (Alquiler 450 + Súper 82.50 → 532,50) + 12.500 + 8.000; COP has no cents.
    expect(find.text(r'$21.033'), findsOneWidget);
  });
}
