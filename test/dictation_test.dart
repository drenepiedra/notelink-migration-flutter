import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:notelink/core/calc_settings.dart';
import 'package:notelink/core/dictation_text.dart';
import 'package:notelink/core/evaluator.dart';
import 'package:notelink/core/platform.dart';
import 'package:notelink/core/expense_summary.dart';
import 'package:notelink/core/models.dart';
import 'package:notelink/core/store.dart';
import 'package:notelink/main.dart';
import 'package:notelink/services/offline_dictation.dart';
import 'package:notelink/theme/app_theme.dart';
import 'package:notelink/widgets/dictation_sheet.dart';
import 'package:notelink/widgets/note_editor.dart';

List<Map<String, Object>> heard(Map<String, double> readings) => [
      {
        'words': [for (final w in readings.keys.first.split(' ')) {'text': w}],
        'alts': [for (final e in readings.entries) {'text': e.key, 'logp': e.value}],
      },
    ];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(CalcSettings.reset);

  group('amounts', () {
    test('gives back the zero lost after "mil"', () {
      final r = dictationFromPieces(heard({'Taxi 800.': -1.04, 'Taxi 800': -2.01, 'Taxi 8000.': -2.01, 'Taxi 8000': -2.37}));
      expect(r.text, 'Taxi 8000');
      expect(r.uncorrected, 'Taxi 800');
      expect(changedAmount(r.text, r.uncorrected!), '800');
    });

    test('leaves a real amount in hundreds alone', () {
      final r = dictationFromPieces(heard({'Agua 1200.': -0.48, 'Agua 1200': -2.49, 'Agua 12000': -5.03}));
      expect(r.text, 'Agua 1200');
      expect(r.uncorrected, isNull);
    });

    test('gives back two zeros and reads "mil" as thousands', () {
      expect(
        dictationFromPieces(heard({'Renta 2000.': -2.4, 'Renta 20000.': -2.4, 'Renta 200000': -2.9})).text,
        'Renta 200000',
      );
      expect(dictationFromPieces(heard({'Luz 1200.': -1.6, 'Luz 12 mil.': -2.5})).text, 'Luz 12000');
    });

    test('corrects each amount of a list on its own', () {
      final r = dictationFromPieces(heard({
        'Pan 1200 y taxi 800.': -1.0,
        'Pan 1200 y taxi 8000.': -1.5,
        'Pan 12000 y taxi 800.': -4.5,
      }));
      expect(r.text, 'Pan 1200 y taxi 8000');
    });

    test('most of what the real engine wrote ends up right', () {
      final phrases = jsonDecode(File('test/data/dictation_amounts.json').readAsStringSync()) as List;
      var asWritten = 0;
      var corrected = 0;
      for (final p in phrases) {
        final r = dictationFromPieces(p['pieces'] as List);
        final said = (p['value'] as num).toDouble();
        if (evaluateLine(r.uncorrected ?? r.text) == said) asWritten++;
        if (evaluateLine(r.text) == said) corrected++;
      }
      expect(phrases, hasLength(95));
      expect(asWritten / phrases.length, lessThan(0.65));
      expect(corrected / phrases.length, greaterThan(0.85));
    });

    test('tidies the text for a note line', () {
      expect(tidyDictation('Café 20,50.'), 'Café 20,50');
      expect(tidyDictation('Pan 3 con 75.'), 'Pan 3.75');
      expect(tidyDictation('Pan dos con 50.'), 'Pan 2.50');
      expect(tidyDictation('Pan con 20 huevos'), 'Pan con 20 huevos');
      expect(tidyDictation('¿Uber 7.5...?'), 'Uber 7.5');
      expect(tidyDictation('Luz 40 y 8000.'), 'Luz 48000');
      expect(tidyDictation('Luz 40 y 8 mil.'), 'Luz 48 mil');
      expect(tidyDictation('Zapatos 40 y 8900.'), 'Zapatos 48900');
      expect(splitExpenseLine(tidyDictation('Café 2. Pan 3, leche 4.')), ['Café 2', 'Pan 3', 'leche 4']);
      CalcSettings.decimalComma = true;
      expect(tidyDictation('Pan 3 con 75.'), 'Pan 3,75');
    });

    test('nothing heard is an empty text', () {
      expect(dictationFromPieces(const []).text, '');
      expect(dictationFromPieces([{'words': [], 'alts': []}]).text, '');
    });

    test('live words: final ones stay, open ones are replaced', () {
      final live = LiveTranscript()
        ..add([{'type': 'partial', 'open': [{'text': 'Al'}], 'tail': []}])
        ..add([{'type': 'partial', 'open': [{'text': 'Almuerzo'}], 'tail': [{'text': '12'}]}]);
      expect(live.text, 'Almuerzo 12');
      live.add([{'type': 'commit', 'words': [{'text': 'Almuerzo'}, {'text': '12.'}]}, {'type': 'eou', 'p': 0.9}]);
      live.add([{'type': 'partial', 'open': [{'text': 'Taxi'}], 'tail': []}]);
      expect(live.text, 'Almuerzo 12. Taxi');
    });
  });

  group('model download', () {
    late Directory dir;
    final content = List.generate(5000, (i) => i % 251);
    final packed = gzip.encode(content);
    ModelFile file(String sum) => ModelFile(name: 'm.bin', url: 'https://example.com/m.gz', bytes: packed.length, sha256: sum);

    setUp(() => dir = Directory.systemTemp.createTempSync('model'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('unpacks the file and does not download it twice', () async {
      var requests = 0;
      final client = MockClient((_) async {
        requests++;
        return http.Response.bytes(packed, 200);
      });
      final files = [file(sha256.convert(packed).toString())];
      double? last;
      await downloadModel(dir, files, onProgress: (p) => last = p, client: client);
      await downloadModel(dir, files, onProgress: (_) {}, client: client);
      expect(File('${dir.path}/m.bin').readAsBytesSync(), content);
      expect(last, 1);
      expect(requests, 1);
      expect(dir.listSync(), hasLength(1));
    });

    test('a damaged or refused download leaves nothing behind', () async {
      final damaged = MockClient((_) async => http.Response.bytes(packed, 200));
      await expectLater(downloadModel(dir, [file('0')], onProgress: (_) {}, client: damaged), throwsFormatException);
      final refused = MockClient((_) async => http.Response('', 404));
      await expectLater(
        downloadModel(dir, [file('0')], onProgress: (_) {}, client: refused),
        throwsA(isA<HttpException>()),
      );
      expect(dir.listSync(), isEmpty);
    });
  });

  group('sheet', () {
    late Directory dir;
    late List<String> calls;
    late bool microphone;
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    late List<Map<String, Object>> recording;
    Completer<void>? starting;

    setUp(() {
      debugIsDesktop = false;
      recording = heard({'Taxi 800.': -1.0, 'Taxi 8000.': -1.4});
      starting = null;
      dir = Directory.systemTemp.createTempSync('model');
      calls = [];
      microphone = true;
      messenger.setMockMethodCallHandler(OfflineDictation.channel, (call) async {
        calls.add(call.method);
        return switch (call.method) {
          'modelDir' => dir.path,
          'permission' => microphone,
          'start' => starting?.future,
          'stop' => jsonEncode(recording),
          _ => null,
        };
      });
    });
    tearDown(() {
      debugIsDesktop = null;
      messenger.setMockMethodCallHandler(OfflineDictation.channel, null);
      dir.deleteSync(recursive: true);
    });

    void installModel() {
      for (final f in [OfflineDictation.speech, OfflineDictation.silence]) {
        File('${dir.path}/${f.name}').writeAsStringSync('x');
      }
    }

    Future<void> engine(WidgetTester tester, String method, [Object? value]) async {
      await messenger.handlePlatformMessage(
        OfflineDictation.channel.name,
        const StandardMethodCodec().encodeMethodCall(MethodCall(method, value)),
        (_) {},
      );
      await tester.pump();
    }

    Future<Future<DictationOutcome?>> open(WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final store = AppStore()..language = 'es';
      addTearDown(store.dispose);
      late BuildContext context;
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: store,
          child: AppTheme(
            colors: lightColors,
            dark: false,
            modern: false,
            fontScale: 1,
            child: MaterialApp(
              home: Builder(builder: (c) {
                context = c;
                return const Scaffold();
              }),
            ),
          ),
        ),
      );
      final outcome = showDictationSheet(context);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      return outcome;
    }

    testWidgets('writes what it hears and ends by itself after a pause', (tester) async {
      installModel();
      final outcome = await open(tester);
      expect(find.text('Habla ahora'), findsOneWidget);
      await engine(tester, 'level', 0.05);
      await engine(tester, 'words', jsonEncode([{'type': 'partial', 'open': [{'text': 'Taxi'}], 'tail': [{'text': '800'}]}]));
      expect(find.text('Taxi 800'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 2600));
      await tester.pumpAndSettle();
      expect((await outcome)!.result!.text, 'Taxi 8000');
      expect(calls, containsAllInOrder(['permission', 'start', 'stop']));
    });

    testWidgets('offers the download first, and Google instead', (tester) async {
      final outcome = await open(tester);
      expect(find.text('Descargar'), findsOneWidget);
      expect(calls, isNot(contains('start')));
      await tester.tap(find.text('Usar el dictado de Google'));
      await tester.pumpAndSettle();
      expect((await outcome)!.result, isNull);
    });

    testWidgets('explains a denied microphone', (tester) async {
      installModel();
      microphone = false;
      await open(tester);
      expect(find.textContaining('necesita el micrófono'), findsOneWidget);
      expect(calls, isNot(contains('start')));
    });

    testWidgets('closing it stops the recording', (tester) async {
      installModel();
      final outcome = await open(tester);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(await outcome, isNull);
      expect(calls.last, 'cancel');
    });

    testWidgets('closing it before the microphone opens leaves it closed', (tester) async {
      installModel();
      starting = Completer();
      await open(tester);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      calls.clear();
      starting!.complete();
      await tester.pumpAndSettle();
      expect(calls, ['cancel']);
    });

    testWidgets('a corrected list says so and can go back to what it heard', (tester) async {
      installModel();
      recording = heard({'Pan 1200 y taxi 800.': -1.0, 'Pan 1200 y taxi 8000.': -1.5, 'Pan 12000 y taxi 800.': -9.0});
      await initializeDateFormatting('es');
      SharedPreferences.setMockInitialValues({});
      final store = AppStore();
      await store.load();
      store
        ..setLanguage('es')
        ..hasSeenOnboarding = true;
      final note = store.addNote(
        name: 'Diciembre',
        lines: [NoteLine(id: uid('line'), kind: LineKind.text, text: 'Diciembre')],
      );
      await tester.pumpWidget(ChangeNotifierProvider.value(value: store, child: const NoteLinkApp()));
      await tester.pumpAndSettle();
      List<String> lines() => [for (final l in store.noteById(note)!.lines) if (l.text.isNotEmpty) l.text];

      final editor = tester.state<NoteEditorState>(find.byType(NoteEditor).first);
      final done = editor.dictateExpense();
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.tap(find.text('Listo'));
      await tester.pumpAndSettle();
      await done;
      expect(lines(), ['Diciembre', 'Pan 1200', 'taxi 8000']);
      await tester.tap(find.text('Era 800'));
      await tester.pumpAndSettle();
      expect(lines(), ['Diciembre', 'Pan 1200', 'taxi 800']);
    });

    testWidgets('fits with large text on a small phone', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 480);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(tester);
      expect(tester.takeException(), isNull);
    });
  });
}
