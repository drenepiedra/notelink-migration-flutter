import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:notelink/core/models.dart';
import 'package:notelink/core/store.dart';
import 'package:notelink/main.dart';
import 'package:notelink/screens/calendar_screen.dart';
import 'package:notelink/screens/commands_screen.dart';
import 'package:notelink/screens/debts_screen.dart';
import 'package:notelink/screens/history_screen.dart';
import 'package:notelink/screens/learned_categories_screen.dart';
import 'package:notelink/screens/search_screen.dart';
import 'package:notelink/screens/summary_screen.dart';
import 'package:notelink/widgets/settings_sheet.dart';

/// Android draws the app under the gesture or button bar. At the end of every
/// scroll, the last thing on the screen has to stay above that bar. Add new
/// screens to [screens].
void main() {
  const barHeight = 48.0;
  const screenSize = Size(390, 700);

  const screens = <String, Widget>{
    'summary': SummaryScreen(),
    'learned categories': LearnedCategoriesScreen(),
    'history': HistoryScreen(),
    'debts': DebtsScreen(),
    'calendar': CalendarScreen(),
    'commands': CommandsScreen(),
    'search': SearchScreen(),
  };

  Future<AppStore> openApp(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = screenSize;
    tester.view.padding = const FakeViewPadding(top: 24, bottom: barHeight);
    tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: barHeight);
    addTearDown(tester.view.reset);
    await initializeDateFormatting('es');
    SharedPreferences.setMockInitialValues({});
    final store = AppStore();
    await store.load();
    store.setLanguage('es');
    store.hasSeenOnboarding = true;
    final now = DateTime.now().millisecondsSinceEpoch;
    store.addNote(name: 'Gastos', lines: [
      for (var i = 0; i < 30; i++)
        NoteLine(id: 'l$i', kind: LineKind.text, text: 'almuerzo ${i + 10}', createdAt: now),
    ]);
    for (var i = 0; i < 30; i++) {
      store.setCategoryOverride('palabra$i', 'food');
    }
    await tester.pumpWidget(ChangeNotifierProvider.value(value: store, child: const NoteLinkApp()));
    await tester.pumpAndSettle();
    return store;
  }

  /// Scrolls every vertical list to its end and checks what is drawn last.
  Future<void> expectClearOfBar(WidgetTester tester, Finder root) async {
    final lists = find.descendant(of: root, matching: find.byType(Scrollable));
    for (final state in tester.stateList<ScrollableState>(lists).toList()) {
      if (state.position.axis != Axis.vertical) continue;
      // Lazy lists learn their real length while they scroll.
      for (var i = 0; i < 50 && state.position.pixels < state.position.maxScrollExtent; i++) {
        state.position.jumpTo(state.position.maxScrollExtent);
        await tester.pump();
      }
    }
    await tester.pumpAndSettle();
    final content = find.descendant(
      of: root,
      matching: find.byWidgetPredicate((w) => w is RichText || w is ButtonStyleButton || w is IconButton),
    );
    expect(content, findsWidgets);
    for (final element in content.evaluate()) {
      final rect = tester.getRect(find.byElementPredicate((e) => e == element));
      expect(
        rect.bottom,
        lessThanOrEqualTo(screenSize.height - barHeight),
        reason: '${element.widget} is under the system bar',
      );
    }
  }

  for (final MapEntry(key: name, value: screen) in screens.entries) {
    testWidgets('$name stays above the system bar', (tester) async {
      await openApp(tester);
      tester.state<NavigatorState>(find.byType(Navigator).first).push(MaterialPageRoute<void>(builder: (_) => screen));
      await tester.pumpAndSettle();
      await expectClearOfBar(tester, find.byWidget(screen));
    });
  }

  testWidgets('the export button can be tapped at the end of the summary', (tester) async {
    await openApp(tester);
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .push(MaterialPageRoute<void>(builder: (_) => const SummaryScreen()));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Exportar CSV'), 400, scrollable: find.byType(Scrollable).first);
    await expectClearOfBar(tester, find.byType(SummaryScreen));
    expect(find.text('Exportar CSV').hitTestable(), findsOneWidget);
  });

  testWidgets('sheets stay above the system bar', (tester) async {
    final store = await openApp(tester);
    final context = tester.element(find.byType(Scaffold).first);
    for (final open in <void Function()>[
      () => showSettingsSheet(context),
      () => showCurrencyPicker(context, store),
      () => showLegalSheet(context),
    ]) {
      open();
      await tester.pumpAndSettle();
      await expectClearOfBar(tester, find.byType(BottomSheet));
      Navigator.of(context).pop();
      await tester.pumpAndSettle();
    }
  });
}
