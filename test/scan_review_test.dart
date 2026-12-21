import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:notelink/core/calc_settings.dart';
import 'package:notelink/core/sheet_parser.dart';
import 'package:notelink/core/store.dart';
import 'package:notelink/screens/receipt_scanner_screen.dart';
import 'package:notelink/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(CalcSettings.reset);

  testWidgets('scanned expenses become a new note', (tester) async {
    await initializeDateFormatting('es');
    SharedPreferences.setMockInitialValues({});
    final store = AppStore();
    await store.load();
    store.setLanguage('es');
    store.setCurrency('COP');
    store.setNumberFormat('comma');
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final scan = parseExpenseSheet(['Gastos semana', 'almuerzo 12.500', 'uber 8 mil', 'Total 20.500']);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: store,
      child: AppTheme(
        colors: lightColors,
        dark: false,
        modern: false,
        fontScale: 1,
        child: MaterialApp(home: Scaffold(body: ScanReviewSheet(scan: scan))),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Gastos encontrados'), findsOneWidget);
    expect(find.text(r'$12.500'), findsOneWidget);
    expect(find.text(r'$8.000'), findsOneWidget);
    final before = store.notes.length;
    await tester.tap(find.text('Crear nota'));
    await tester.pumpAndSettle();
    expect(store.notes.length, before + 1);
    final note = store.notes.last;
    expect(note.name, 'Gastos semana');
    expect(note.lines.map((l) => l.text), ['Gastos semana', 'Almuerzo 12.500', 'Uber 8 mil', 'Total']);
  });
}
