import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:notelink/core/models.dart';
import 'package:notelink/core/platform.dart';
import 'package:notelink/core/store.dart';
import 'package:notelink/main.dart';
import 'package:notelink/screens/receipt_scanner_screen.dart';
import 'package:notelink/screens/search_screen.dart';
import 'package:notelink/services/backup_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppStore> pumpDesktop(WidgetTester tester, {Size size = const Size(1100, 740)}) async {
  debugIsDesktop = true;
  addTearDown(() => debugIsDesktop = null);
  await initializeDateFormatting('es');
  SharedPreferences.setMockInitialValues({});
  final store = AppStore();
  await store.load();
  store.setLanguage('es');
  store.hasSeenOnboarding = true;
  store.addNote(
    name: 'Diciembre',
    lines: [
      for (final text in ['Diciembre', 'almuerzo 12', 'taxi 8', 'mercado 45'])
        NoteLine(id: uid('line'), kind: LineKind.text, text: text),
    ],
  );
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ChangeNotifierProvider.value(value: store, child: const NoteLinkApp()));
  await tester.pumpAndSettle();
  return store;
}

Future<void> ctrl(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pumpAndSettle();
}

EditableTextState focusedField(WidgetTester tester) => tester
    .stateList<EditableTextState>(find.byType(EditableText))
    .firstWhere((state) => state.widget.focusNode.hasFocus);

void main() {
  testWidgets('wide windows dock the menu and narrow ones keep the drawer', (tester) async {
    await pumpDesktop(tester);
    expect(find.text('Resumen del mes').hitTestable(), findsOneWidget);
    await ctrl(tester, LogicalKeyboardKey.keyB);
    expect(find.text('Resumen del mes'), findsNothing);

    tester.view.physicalSize = const Size(420, 740);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.menu).first);
    await tester.pumpAndSettle();
    expect(find.text('Resumen del mes').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keyboard shortcuts', (tester) async {
    final store = await pumpDesktop(tester);
    final count = store.notes.length;
    await ctrl(tester, LogicalKeyboardKey.keyN);
    expect(store.notes.length, count + 1);
    await ctrl(tester, LogicalKeyboardKey.keyW);
    expect(store.notes.length, count);

    await ctrl(tester, LogicalKeyboardKey.keyF);
    expect(find.byType(SearchScreen), findsOneWidget);
    // Shortcuts belong to the main screen only.
    await ctrl(tester, LogicalKeyboardKey.keyN);
    expect(store.notes.length, count);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(SearchScreen), findsNothing);

    final before = store.selectedTab;
    await ctrl(tester, LogicalKeyboardKey.tab);
    expect(store.selectedTab, isNot(before));
  });

  testWidgets('arrows move between lines keeping the column', (tester) async {
    await pumpDesktop(tester);
    await tester.tap(find.text('almuerzo 12'));
    await tester.pump();
    focusedField(tester).widget.controller.selection = const TextSelection.collapsed(offset: 3);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(focusedField(tester).widget.controller.text, 'taxi 8');
    expect(focusedField(tester).widget.controller.selection, const TextSelection.collapsed(offset: 3));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(focusedField(tester).widget.controller.text, 'Diciembre');
  });

  testWidgets('right click on a line number opens its options', (tester) async {
    await pumpDesktop(tester);
    await tester.tap(find.text('2').first, buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.text('Copiar línea'), findsOneWidget);
  });

  testWidgets('the scanner asks for a photo instead of the camera', (tester) async {
    await pumpDesktop(tester);
    await tester.tap(find.text('Escanear nota'));
    await tester.pumpAndSettle();
    expect(find.byType(ReceiptScannerScreen), findsOneWidget);
    expect(find.text('Elegir foto'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('a backup carries every setting to another device', () async {
    SharedPreferences.setMockInitialValues({});
    final phone = AppStore();
    await phone.load();
    phone
      ..currency = 'COP'
      ..numberFormat = 'comma'
      ..monthlyBudget = 500
      ..categoryBudgets = {'food': 120}
      ..categoryOverrides = {'pan': 'food'}
      ..colorTheme = 'ambar';
    final computer = AppStore();
    await computer.load();
    computer.replaceAll(parseBackup(serializeBackup(phone)));
    expect(computer.currency, 'COP');
    expect(computer.numberFormat, 'comma');
    expect(computer.monthlyBudget, 500);
    expect(computer.categoryBudgets, {'food': 120});
    expect(computer.categoryOverrides, {'pan': 'food'});
    expect(computer.colorTheme, 'ambar');
  });

  testWidgets('with the offline dictation off, Ctrl+D opens the one of the system', (tester) async {
    final calls = <String>[];
    const channel = MethodChannel('notelink/desktop');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return true;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    final store = await pumpDesktop(tester);
    store.setOfflineVoice(false);
    store.selectTab(store.notes.first.id);
    await tester.pumpAndSettle();
    await ctrl(tester, LogicalKeyboardKey.keyD);
    await tester.pump(const Duration(milliseconds: 300));
    expect(calls, ['startDictation']);
  });
}
