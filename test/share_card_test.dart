import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:notelink/core/note_calc.dart';
import 'package:notelink/core/share_content.dart';
import 'package:notelink/core/store.dart';
import 'package:notelink/theme/app_theme.dart';
import 'package:notelink/widgets/common.dart';
import 'package:notelink/widgets/share_card.dart';

Widget host(Widget child) => MaterialApp(
      home: AppTheme(
        colors: lightColors,
        dark: false,
        modern: false,
        fontScale: 1,
        child: Scaffold(body: Center(child: child)),
      ),
    );

void main() {
  test('whole-note share content skips the title and keeps line numbers/values', () async {
    SharedPreferences.setMockInitialValues({});
    final store = AppStore();
    await store.load();
    final note = store.notes.first;
    final calc = computeNote(note, {});
    final lines = buildNoteShareLines(
      note: note,
      calc: calc,
      linksById: const {},
      showCents: store.showCents,
    );
    expect(noteShareTitle(note, 'Untitled'), 'Example');
    expect(lines.map((l) => l.number).toList(), [2, 3, 4]);
    expect(lines.map((l) => l.text).toList(), ['Rent 450', 'Rice 82.50', 'Total']);
    expect(lines.first.value, isNotNull);
    expect(lines.last.value, isNotNull);
    expect(lines.last.bold, isTrue);
    expect(lines.last.strongValue, isTrue);
  });

  testWidgets('ShareCard shows logo, note title and lines', (tester) async {
    await tester.pumpWidget(
      host(
        const ShareCard(
          appName: 'NoteLink',
          title: 'Mi nota',
          lines: [
            ShareLineData(number: 2, text: 'Rent 450', value: r'$450.00'),
            ShareLineData(number: 3, text: 'Total', value: r'$450.00', bold: true, strongValue: true),
          ],
        ),
      ),
    );
    expect(find.byType(AppMark), findsOneWidget);
    expect(find.text('NoteLink'), findsOneWidget);
    expect(find.text('Mi nota'), findsOneWidget);
    expect(find.text('Rent 450'), findsOneWidget);
    expect(find.text('Total'), findsOneWidget);
    expect(find.text(r'$450.00'), findsNWidgets(2));
  });

  testWidgets('ShareCard single mode shows only the shared line', (tester) async {
    await tester.pumpWidget(
      host(
        const ShareCard(
          appName: 'NoteLink',
          single: true,
          lines: [
            ShareLineData(number: 2, text: 'Rent 450', value: r'$450.00', incomeValue: true),
          ],
        ),
      ),
    );
    expect(find.byType(AppMark), findsOneWidget);
    expect(find.text('NoteLink'), findsOneWidget);
    expect(find.text('Rent 450'), findsOneWidget);
    expect(find.text(r'$450.00'), findsOneWidget);
    expect(find.text('2'), findsNothing);
  });
}
