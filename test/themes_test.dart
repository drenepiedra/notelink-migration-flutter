import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:notelink/core/calc_settings.dart';
import 'package:notelink/core/models.dart';
import 'package:notelink/core/store.dart';
import 'package:notelink/main.dart';
import 'package:notelink/screens/summary_screen.dart';
import 'package:notelink/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(CalcSettings.reset);

  // Use the app's real fonts: the default test font is much wider and would
  // report overflows that cannot happen on a phone.
  setUpAll(() async {
    for (final family in ['Manrope', 'JetBrainsMono']) {
      final loader = FontLoader(family);
      for (final file in Directory('assets/fonts').listSync().whereType<File>()) {
        if (file.uri.pathSegments.last.startsWith(family)) {
          loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
        }
      }
      await loader.load();
    }
  });


  Future<AppStore> pumpApp(WidgetTester tester, {double scale = 1}) async {
    await initializeDateFormatting('es');
    SharedPreferences.setMockInitialValues({});
    final store = AppStore();
    await store.load();
    store.setLanguage('es');
    store.setCurrency('COP');
    store.setNumberFormat('comma');
    store.hasSeenOnboarding = true;
    store.setFontScale(scale);
    final now = DateTime.now().millisecondsSinceEpoch;
    store.addNote(name: 'Diciembre con nombre largo', lines: [
      NoteLine(id: 'a0', kind: LineKind.text, text: 'Gastos', createdAt: now),
      NoteLine(id: 'a1', kind: LineKind.text, text: 'mercado 85.000.000', createdAt: now),
      NoteLine(id: 'a2', kind: LineKind.text, text: 'sueldo 200.000.000', createdAt: now),
      NoteLine(id: 'a3', kind: LineKind.text, text: 'total', createdAt: now),
    ]);
    tester.view.physicalSize = const Size(320 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChangeNotifierProvider.value(value: store, child: const NoteLinkApp()));
    await tester.pumpAndSettle();
    return store;
  }

  AppColors current(WidgetTester tester) => tester.widget<AppTheme>(find.byType(AppTheme)).colors;

  testWidgets('themes apply in the classic look and the dark switch still works', (tester) async {
    final store = await pumpApp(tester);
    expect(current(tester), lightColors);
    for (final palette in palettes) {
      store.setColorTheme(palette.id);
      await tester.pumpAndSettle();
      expect(current(tester), paletteColors(palette));
      expect(store.darkMode, palette.dark);
      expect(tester.takeException(), isNull);
    }
    store.setDarkMode(true);
    await tester.pumpAndSettle();
    expect(store.colorTheme, 'auto');
    expect(current(tester), darkColors);
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('note, menu and summary fit a small phone with large text', (tester) async {
    final store = await pumpApp(tester, scale: 1.4);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byIcon(Icons.menu).first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.text('Ámbar'), 200, scrollable: find.descendant(of: find.byType(Drawer), matching: find.byType(Scrollable)).first);
    await tester.tap(find.text('Ámbar'));
    await tester.pumpAndSettle();
    expect(store.colorTheme, 'ambar');
    await tester.scrollUntilVisible(find.text('Información legal'), 200, scrollable: find.descendant(of: find.byType(Drawer), matching: find.byType(Scrollable)).first);
    expect(tester.takeException(), isNull);
    final context = tester.element(find.byType(Drawer));
    Navigator.of(context).pop();
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.byType(Scaffold).first))
        .push(MaterialPageRoute(builder: (_) => const SummaryScreen()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(ListView).last, const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(milliseconds: 300));
  });
}
