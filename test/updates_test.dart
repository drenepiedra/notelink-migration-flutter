import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:notelink/core/platform.dart';
import 'package:notelink/core/store.dart';
import 'package:notelink/core/version.dart';
import 'package:notelink/main.dart';
import 'package:notelink/services/updates.dart';
import 'package:notelink/widgets/update_dialog.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

final List<int> installer = List.generate(5000, (i) => i % 251);

String page({String version = '9.0.0', String path = 'downloads/NoteLink-9.0.0-windows.exe'}) => jsonEncode({
      'version': version,
      'notes': {'es': 'Más rápida', 'en': 'Faster'},
      'files': {
        'windows': {'path': path, 'size': installer.length, 'sha256': '${sha256.convert(installer)}'},
        'mac': {'path': 'downloads/NoteLink-9.0.0-mac.dmg', 'size': 1, 'sha256': ''},
      },
    });

MockClient serving(String body, {List<int>? file, int status = 200}) => MockClient(
      (request) async => request.url.path.endsWith('version.json')
          ? http.Response.bytes(utf8.encode(body), status)
          : http.Response.bytes(file ?? installer, 200),
    );

AppUpdate sample() => AppUpdate(
      version: '9.0.0',
      notes: const {'es': 'Más rápida', 'en': 'Faster'},
      file: Uri.parse('https://example.com/setup.exe'),
      size: 1,
      sha256: '',
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('the version shown is the one in pubspec.yaml', () {
    expect(File('pubspec.yaml').readAsStringSync(), contains('\nversion: $appVersion+'));
  });

  test('versions are compared by number', () {
    expect(UpdateService.isNewer('1.10.0', '1.9.3'), isTrue);
    expect(UpdateService.isNewer('2.0', '1.9.9'), isTrue);
    expect(UpdateService.isNewer('1.4.0', '1.4.0'), isFalse);
    expect(UpdateService.isNewer('1.4', '1.4.0'), isFalse);
    expect(UpdateService.isNewer('1.3.9', '1.4.0'), isFalse);
  });

  test('offers the installer of each system, only when it is newer', () async {
    final windows = await UpdateService.check(client: serving(page()), system: 'windows');
    expect(windows!.version, '9.0.0');
    expect(windows.notes['es'], 'Más rápida');
    expect(windows.file, UpdateService.feed.resolve('downloads/NoteLink-9.0.0-windows.exe'));
    final mac = await UpdateService.check(client: serving(page()), system: 'mac');
    expect(mac!.file.path, endsWith('mac.dmg'));
    expect(await UpdateService.check(client: serving(page(version: appVersion)), system: 'mac'), isNull);
  });

  test('rejects an installer from another site and a page with errors', () {
    expect(
      UpdateService.check(client: serving(page(path: 'https://other.example/setup.exe')), system: 'windows'),
      throwsFormatException,
    );
    expect(UpdateService.check(client: serving(page(), status: 500), system: 'windows'), throwsA(isA<HttpException>()));
  });

  test('the download is checked and can be cancelled', () async {
    final update = (await UpdateService.check(client: serving(page()), system: 'windows'))!;
    var progress = 0.0;
    final file = await UpdateService.download(update, client: serving(''), onProgress: (p) => progress = p);
    expect(await file!.readAsBytes(), installer);
    expect(progress, 1);
    await file.parent.delete(recursive: true);

    await expectLater(
      UpdateService.download(update, client: serving('', file: installer.sublist(10))),
      throwsFormatException,
    );
    expect(await UpdateService.download(update, client: serving(''), cancelled: () => true), isNull);
  });

  test('"Later" hides only that version, for three days', () async {
    final update = sample();
    expect(await UpdateService.isSnoozed(update), isFalse);
    await UpdateService.remindLater(update);
    expect(await UpdateService.isSnoozed(update), isTrue);
    expect(await UpdateService.isSnoozed(update, now: DateTime.now().add(const Duration(days: 4))), isFalse);
    final next = AppUpdate(version: '9.1.0', notes: const {}, file: update.file, size: 1, sha256: '');
    expect(await UpdateService.isSnoozed(next), isFalse);
  });

  Future<void> pumpApp(WidgetTester tester, {Size size = const Size(1100, 740)}) async {
    debugIsDesktop = true;
    addTearDown(() => debugIsDesktop = null);
    final store = AppStore();
    await store.load();
    store.setLanguage('es');
    store.hasSeenOnboarding = true;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChangeNotifierProvider.value(value: store, child: const NoteLinkApp()));
    await tester.pumpAndSettle();
  }

  testWidgets('the notice is small and "Más tarde" closes it', (tester) async {
    await pumpApp(tester, size: const Size(400, 520));
    final context = tester.element(find.byType(Scaffold).first);
    showUpdateDialog(context, sample());
    await tester.pumpAndSettle();
    expect(find.text('Hay una versión nueva'), findsOneWidget);
    expect(find.text('Más rápida'), findsOneWidget);
    expect(find.text('$appVersion → 9.0.0'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Más tarde'));
    await tester.pumpAndSettle();
    expect(find.byType(UpdateDialog), findsNothing);
    expect(await UpdateService.isSnoozed(sample()), isTrue);
  });

  testWidgets('Settings has a button to look for updates', (tester) async {
    await pumpApp(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.comma);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Buscar actualizaciones'), 200, scrollable: find.byType(Scrollable).last);
    expect(find.text('Buscar actualizaciones'), findsOneWidget);
    expect(find.text('v$appVersion'), findsOneWidget);
  });
}
