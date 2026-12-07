import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:notelink/core/store.dart';
import 'package:notelink/main.dart';
import 'package:notelink/widgets/link_sheets.dart';

void main() {
  testWidgets('bottom sheets tolerate large text', (tester) async {
    await initializeDateFormatting('es');
    SharedPreferences.setMockInitialValues({});
    final store = AppStore();
    await store.load();
    store.setLanguage('es');
    store.setFontScale(1.4);
    store.hasSeenOnboarding = true;
    final link = store.addLink(
      url: 'https://tienda.example.com/zapatillas-running',
      normalizedUrl: 'https://tienda.example.com/zapatillas-running',
      title: 'Zapatillas de running en oferta',
      domain: 'tienda.example.com',
      price: 59.90,
      currency: r'$',
    )!;
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(value: store, child: const NoteLinkApp()),
    );
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(Scaffold).first);

    showBackupSheet(context);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    Navigator.of(context).pop();
    await tester.pumpAndSettle();

    showLinkEditSheet(context, link);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    Navigator.of(context).pop();
    await tester.pumpAndSettle();

    showPriceSheet(
      context,
      link: link,
      beforeTotal: 100,
      afterTotal: 159.9,
      beforeBalance: 50,
      afterBalance: -9.9,
      currency: r'$',
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    Navigator.of(context).pop();
    await tester.pumpAndSettle();

    showFolderSheet(context, pick: true);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    Navigator.of(context).pop();
    await tester.pumpAndSettle();

    showLinkDetailSheet(context, link: link, fromNote: false);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    Navigator.of(context).pop();
    await tester.pumpAndSettle();

    await tester.pump(const Duration(milliseconds: 300));
  });
}
