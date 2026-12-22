import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:notelink/core/store.dart';
import 'package:notelink/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('app boots, note calculates and settings opens', (tester) async {
    await initializeDateFormatting('en');
    SharedPreferences.setMockInitialValues({});
    final store = AppStore();
    await store.load();
    store.setLanguage('en');
    store.hasSeenOnboarding = true;
    store.setShowCents(true);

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

    expect(find.text('Example'), findsWidgets);
    expect(find.text('Total'), findsWidgets);

    final fields = find.byType(TextField);
    expect(fields, findsWidgets);
    await tester.tap(fields.at(2));
    await tester.pumpAndSettle();
    await tester.enterText(fields.at(2), 'Coffee 3.20 × 8');
    await tester.pumpAndSettle();
    expect(find.text(r'$25.60'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.more_horiz).first);
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close).last);
    await tester.pumpAndSettle();
  });
}
