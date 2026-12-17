import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:notelink/core/store.dart';
import 'package:notelink/main.dart';
import 'package:notelink/screens/calendar_screen.dart';
import 'package:notelink/theme/app_theme.dart';

Future<AppStore> pumpApp(WidgetTester tester) async {
  await initializeDateFormatting('es');
  SharedPreferences.setMockInitialValues({});
  final store = AppStore();
  await store.load();
  store.setLanguage('es');
  store.hasSeenOnboarding = true;
  tester.view.physicalSize = const Size(1080, 2200);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ChangeNotifierProvider.value(value: store, child: const NoteLinkApp()),
  );
  await tester.pumpAndSettle();
  // Let the debounced persistence timer created by setLanguage run.
  await tester.pump(const Duration(milliseconds: 300));
  return store;
}

void main() {
  testWidgets('a single tap focuses a note line', (tester) async {
    await pumpApp(tester);
    final fields = find.byType(TextField);
    expect(fields, findsWidgets);
    final second = fields.at(1);

    await tester.tapAt(tester.getCenter(second));
    await tester.pump();

    final node = tester.widget<TextField>(second).focusNode;
    expect(node?.hasFocus, isTrue);
  });

  testWidgets('quick keys insert into the focused line', (tester) async {
    final store = await pumpApp(tester);
    final second = find.byType(TextField).at(1);

    await tester.tapAt(tester.getCenter(second));
    await tester.pump();
    await tester.enterText(second, 'Rent 450');
    await tester.pump();

    final node = tester.widget<TextField>(second).focusNode;
    expect(node?.hasFocus, isTrue);

    await tester.tap(find.text('+').last);
    await tester.pump();

    expect(store.notes.first.lines[1].text, 'Rent 450+');
    expect(node?.hasFocus, isTrue);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('long press opens the blurred line menu', (tester) async {
    final store = await pumpApp(tester);
    final second = find.byType(TextField).at(1);
    final secondText = store.notes.first.lines[1].text;

    await tester.longPressAt(tester.getCenter(second));
    await tester.pumpAndSettle();

    expect(find.byType(BackdropFilter), findsOneWidget);
    final backdrop = tester.widget<BackdropFilter>(find.byType(BackdropFilter));
    expect(backdrop.filter, isA<ImageFilter>());
    expect(find.text('Copiar línea'), findsOneWidget);
    expect(find.text('Eliminar'), findsOneWidget);
    expect(find.text(secondText), findsWidgets);

    // Tapping the dimmed backdrop closes it.
    await tester.tapAt(const Offset(12, 12));
    await tester.pumpAndSettle();
    expect(find.byType(BackdropFilter), findsNothing);
    expect(store.notes.first.lines.length, greaterThan(1));
  });

  testWidgets('theme selection stays consistent between palette and dark mode', (tester) async {
    final store = await pumpApp(tester);
    store.setAppearance('pro');
    store.setColorTheme('dark');
    await tester.pumpAndSettle();
    expect(store.darkMode, isTrue);
    expect(AppTheme.of(tester.element(find.byType(Scaffold).first)).dark, isTrue);

    store.setColorTheme('sepia');
    await tester.pumpAndSettle();
    expect(store.darkMode, isFalse);
    final sepia = AppTheme.of(tester.element(find.byType(Scaffold).first));
    expect(sepia.dark, isFalse);
    expect(sepia.colors.bg, paletteColors(getPalette('sepia')!).bg);

    // The dark mode switch takes over again (back to Auto) instead of
    // leaving a palette that ignores it.
    store.setDarkMode(true);
    await tester.pumpAndSettle();
    expect(store.colorTheme, 'auto');
    expect(store.darkMode, isTrue);
    expect(AppTheme.of(tester.element(find.byType(Scaffold).first)).dark, isTrue);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('modern appearance is notes only', (tester) async {
    final store = await pumpApp(tester);
    const clipboardTab = ValueKey('tab.clipboard');
    expect(find.byKey(clipboardTab), findsOneWidget);

    store.setAppearance('pro');
    await tester.pumpAndSettle();
    expect(store.selectedTab, store.activeNoteId);
    expect(find.byKey(clipboardTab), findsNothing);
    expect(tester.takeException(), isNull);

    store.setAppearance('classic');
    await tester.pumpAndSettle();
    expect(find.byKey(clipboardTab), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('opening the drawer dismisses the keyboard of the focused line', (tester) async {
    await pumpApp(tester);
    final second = find.byType(TextField).at(1);
    await tester.tapAt(tester.getCenter(second));
    await tester.pump();
    final node = tester.widget<TextField>(second).focusNode;
    expect(node?.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.tap(find.byIcon(Icons.menu).first);
    await tester.pump();
    await tester.pumpAndSettle();

    expect(node?.hasFocus, isFalse);
    expect(tester.testTextInput.isVisible, isFalse);
    expect(find.text('Historial'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('pro settings fit with large text', (tester) async {
    final store = await pumpApp(tester);
    store.setFontScale(1.4);
    store.setAppearance('pro');
    store.setColorTheme('light');
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(find.byIcon(Icons.more_vert).first));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('TEMA DE COLOR'), findsOneWidget);
    expect(find.text('Oscuro'), findsOneWidget);
    expect(find.text('Alto contraste'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('subscriptions show bundled brand icons', (tester) async {
    final store = await pumpApp(tester);
    store.setAppearance('pro');
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(Scaffold).first);
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CalendarScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Suscripciones'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(SvgPicture), findsWidgets);
    expect(find.text('Netflix'), findsOneWidget);
    Navigator.of(context).pop();
    await tester.pumpAndSettle();
    Navigator.of(context).pop();
    await tester.pumpAndSettle();
  });
}
