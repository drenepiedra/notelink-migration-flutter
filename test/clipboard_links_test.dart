import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:notelink/core/models.dart';
import 'package:notelink/core/note_calc.dart';
import 'package:notelink/core/store.dart';
import 'package:notelink/main.dart';
import 'package:notelink/services/link_metadata.dart';

const fixture1 = 'https://tienda.example.com/zapatillas-running';
const fixture2 = 'https://outdoor.example.com/mochila-viaje';

class Harness {
  final AppStore store;
  final List<String?> clip;
  const Harness(this.store, this.clip);
}

Future<Harness> pumpClassic(WidgetTester tester, {String? clipboard}) async {
  await initializeDateFormatting('en');
  SharedPreferences.setMockInitialValues({});
  final store = AppStore();
  await store.load();
  store.hasSeenOnboarding = true;
  store.selectTab('clipboard');
  final clip = <String?>[clipboard];
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.getData') {
      final text = clip[0];
      return text == null ? null : <String, dynamic>{'text': text};
    }
    return null;
  });
  addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
  tester.view.physicalSize = const Size(1080, 2200);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ChangeNotifierProvider.value(value: store, child: const NoteLinkApp()),
  );
  await tester.pump();
  await tester.pumpAndSettle();
  return Harness(store, clip);
}

void main() {
  test('extracts links from clipboard text and parses localized prices', () {
    expect(
      extractUrlFromText('Mira esto https://tienda.example.com/zapatillas-running?utm_source=ig, corre!'),
      fixture1,
    );
    expect(extractUrlFromText('www.tienda.example.com/a?x=1'), 'https://www.tienda.example.com/a?x=1');
    expect(extractUrlFromText('v1.2.3'), isNull);
    expect(extractUrlFromText('hola mundo'), isNull);
    expect(parsePriceString('59.900'), 59900);
    expect(parsePriceString(r'$59.90'), 59.9);
    expect(parsePriceString('1,234.56'), 1234.56);
    expect(parsePriceString('1.234,56'), 1234.56);
    expect(parsePriceString('12,50'), 12.5);
    expect(parsePriceString('0.750'), 0.75);
  });

  testWidgets('copied link appears at once with price and adds to the note as an expense', (tester) async {
    final h = await pumpClassic(
      tester,
      clipboard: 'Look at this https://tienda.example.com/zapatillas-running?utm_source=whatsapp awesome',
    );
    final store = h.store;
    expect(store.links, hasLength(1));
    final link = store.links.first;
    expect(link.normalizedUrl, fixture1);
    expect(link.title, 'Zapatillas de running en oferta');
    expect(link.price, 59.9);
    expect(find.text('Zapatillas de running en oferta'), findsOneWidget);
    expect(find.text(r'$59.90'), findsOneWidget);

    // A second copy while the app is open is picked up when it regains focus.
    h.clip[0] = 'https://outdoor.example.com/mochila-viaje?igshid=abc';
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pumpAndSettle();
    expect(store.links, hasLength(2));
    expect(store.links.any((l) => l.normalizedUrl == fixture2 && l.price == 34.5), isTrue);

    // Add the first link to the active note from its detail sheet.
    await tester.tap(find.text('Zapatillas de running en oferta'));
    await tester.pumpAndSettle();
    expect(find.text('Add to note'), findsOneWidget);
    await tester.tap(find.text('Add to note'));
    await tester.pumpAndSettle();
    final note = store.activeNote!;
    expect(store.selectedTab, note.id);
    expect(note.lines.any((l) => l.kind == LineKind.link && l.linkId == link.id), isTrue);
    final calc = computeNote(note, {for (final l in store.links) l.id: l});
    expect(calc.spent, closeTo(450 + 82.5 + 59.9, 0.01));
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('swipe right edits the link and swipe left deletes it', (tester) async {
    final h = await pumpClassic(tester);
    final store = h.store;
    store.addLink(
      url: fixture1,
      normalizedUrl: fixture1,
      title: 'Zapatillas de running en oferta',
      domain: 'tienda.example.com',
      price: 59.9,
      currency: r'$',
      tint: '#DDEBE5',
    );
    store.addLink(
      url: fixture2,
      normalizedUrl: fixture2,
      title: 'Mochila de viaje resistente',
      domain: 'outdoor.example.com',
      price: 34.5,
      currency: r'$',
      tint: '#F6E3D3',
    );
    await tester.pumpAndSettle();
    expect(find.text('Zapatillas de running en oferta'), findsOneWidget);
    expect(find.text('Mochila de viaje resistente'), findsOneWidget);

    // Swipe right → edit sheet.
    await tester.drag(find.text('Zapatillas de running en oferta'), const Offset(420, 0));
    await tester.pumpAndSettle();
    expect(find.text('Edit link'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Zapatillas nuevas');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(store.links.firstWhere((l) => l.normalizedUrl == fixture1).title, 'Zapatillas nuevas');
    expect(find.text('Zapatillas nuevas'), findsOneWidget);

    // Swipe left → delete.
    await tester.drag(find.text('Zapatillas nuevas'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(store.links.any((l) => l.normalizedUrl == fixture1), isFalse);
    expect(find.text('Zapatillas nuevas'), findsNothing);
    expect(find.text('Mochila de viaje resistente'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
  });
}
