import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:notelink/core/store.dart';
import 'package:notelink/main.dart';
import 'package:notelink/screens/calendar_screen.dart';
import 'package:notelink/screens/commands_screen.dart';
import 'package:notelink/screens/debts_screen.dart';
import 'package:notelink/screens/history_screen.dart';

Future<AppStore> pumpApp(WidgetTester tester) async {
  await initializeDateFormatting('en');
  SharedPreferences.setMockInitialValues({});
  final store = AppStore();
  await store.load();
  store.setLanguage('en');
  store.hasSeenOnboarding = true;
  store.addLink(
    url: 'https://shop.example.com/shoes',
    normalizedUrl: 'https://shop.example.com/shoes',
    title: 'Running shoes',
    domain: 'shop.example.com',
    price: 59.90,
    currency: r'$',
  );
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: store,
      child: const NoteLinkApp(),
    ),
  );
  await tester.pumpAndSettle();
  return store;
}

void main() {
  testWidgets('clipboard, link detail and settings', (tester) async {
    final store = await pumpApp(tester);
    await tester.tap(find.byIcon(Icons.content_paste).first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Save links when copied'), findsOneWidget);
    expect(find.text('Running shoes'), findsOneWidget);

    await tester.drag(find.text('Running shoes'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Running shoes'), findsNothing);
    store.addLink(
      url: 'https://shop.example.com/shoes',
      normalizedUrl: 'https://shop.example.com/shoes',
      title: 'Running shoes',
      domain: 'shop.example.com',
      price: 59.90,
      currency: r'$',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Running shoes'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Add to note'), findsOneWidget);
    expect(find.text('Open'), findsOneWidget);
    Navigator.of(tester.element(find.text('Add to note'))).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.more_horiz).first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Settings'), findsOneWidget);
    await tester.tap(find.text('Modern'));
    await tester.pumpAndSettle();
    expect(store.appearance, 'pro');
    Navigator.of(tester.element(find.text('Settings'))).pop();
    await tester.pumpAndSettle();

    store.setAppearance('cards');
    await tester.pumpAndSettle();
    expect(find.text('Notes'), findsOneWidget);
    expect(find.text('Folders'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byIcon(Icons.add).last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    Navigator.of(tester.element(find.text('Save'))).pop();
    await tester.pumpAndSettle();

    store.deleteNote(store.activeNoteId);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    store.createNote();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('secondary screens render', (tester) async {
    await pumpApp(tester);
    final context = tester.element(find.byType(Scaffold).first);
    for (final screen in [
      const HistoryScreen(),
      const DebtsScreen(),
      const CalendarScreen(),
      const CommandsScreen(),
    ]) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      Navigator.of(context).pop();
      await tester.pumpAndSettle();
    }
  });
}
