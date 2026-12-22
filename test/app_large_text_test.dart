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

void main() {
  testWidgets('large text and Spanish layout', (tester) async {
    await initializeDateFormatting('es');
    SharedPreferences.setMockInitialValues({});
    final store = AppStore();
    await store.load();
    store.setLanguage('es');
    store.setFontScale(1.4);
    store.hasSeenOnboarding = true;
    store.addLink(
      url: 'https://tienda.example.com/zapatillas-running',
      normalizedUrl: 'https://tienda.example.com/zapatillas-running',
      title: 'Zapatillas de running en oferta',
      domain: 'tienda.example.com',
      price: 59.90,
      currency: r'$',
    );
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(value: store, child: const NoteLinkApp()),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byIcon(Icons.content_paste).first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byIcon(Icons.more_horiz).first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    Navigator.of(tester.element(find.text('Ajustes'))).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.content_paste).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zapatillas de running en oferta'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    Navigator.of(tester.element(find.text('Agregar a la nota'))).pop();
    await tester.pumpAndSettle();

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

    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DebtsScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add).first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    Navigator.of(context).pop();
    await tester.pumpAndSettle();
    Navigator.of(context).pop();
    await tester.pumpAndSettle();

    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CalendarScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add).first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    Navigator.of(context).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Suscripciones'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    Navigator.of(context).pop();
    await tester.pumpAndSettle();
    Navigator.of(context).pop();
    await tester.pumpAndSettle();

    store.setAppearance('cards');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    store.setAppearance('pro');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
