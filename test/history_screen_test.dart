import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:notelink/core/models.dart';
import 'package:notelink/core/store.dart';
import 'package:notelink/main.dart';
import 'package:notelink/screens/history_screen.dart';

void main() {
  Note note(String name, DateTime day) => Note(
        id: name,
        name: name,
        createdAt: day.millisecondsSinceEpoch,
        lines: [NoteLine(id: 'l-$name', kind: LineKind.text, text: 'pan 5', createdAt: day.millisecondsSinceEpoch)],
      );

  Future<AppStore> openHistory(WidgetTester tester, {required List<Note> notes, List<Note> deleted = const []}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await initializeDateFormatting('es');
    SharedPreferences.setMockInitialValues({});
    final store = AppStore();
    await store.load();
    store.setLanguage('es');
    store.hasSeenOnboarding = true;
    store.notes = notes;
    store.trash = [for (final n in deleted) TrashNote(note: n, deletedAt: DateTime(2026, 12).millisecondsSinceEpoch, index: 0)];
    store.activeNoteId = notes.first.id;
    store.selectedTab = notes.first.id;
    await tester.pumpWidget(ChangeNotifierProvider.value(value: store, child: const NoteLinkApp()));
    await tester.pumpAndSettle();
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .push(MaterialPageRoute<void>(builder: (_) => const HistoryScreen()));
    await tester.pumpAndSettle();
    return store;
  }

  Finder inHistory(Finder finder) => find.descendant(of: find.byType(HistoryScreen), matching: finder);
  double top(WidgetTester tester, String name) => tester.getTopLeft(inHistory(find.text(name))).dy;

  testWidgets('active and deleted notes share one line, oldest first', (tester) async {
    await openHistory(
      tester,
      notes: [note('Casa', DateTime(2026, 5, 10)), note('Compra', DateTime(2026, 1, 1))],
      deleted: [note('Cine', DateTime(2026, 2, 2))],
    );
    expect(top(tester, 'Compra'), lessThan(top(tester, 'Cine')));
    expect(top(tester, 'Cine'), lessThan(top(tester, 'Casa')));
    expect(inHistory(find.text('1/1/26')), findsOneWidget);
    expect(inHistory(find.textContaining('eliminada')), findsOneWidget);
    expect(inHistory(find.text('1 línea')), findsNWidgets(3));
    expect(find.byTooltip('Restaurar'), findsOneWidget);
    expect(find.byTooltip('Eliminar nota'), findsNWidgets(2));
  });

  testWidgets('a note is deleted, restored and deleted for good without leaving the line', (tester) async {
    final store = await openHistory(
      tester,
      notes: [note('Compra', DateTime(2026, 1, 1)), note('Casa', DateTime(2026, 5, 10))],
    );
    await tester.tap(find.byTooltip('Eliminar nota').first);
    await tester.pumpAndSettle();
    expect(store.trash.single.note.name, 'Compra');
    expect(top(tester, 'Compra'), lessThan(top(tester, 'Casa')));

    await tester.tap(find.byTooltip('Restaurar'));
    await tester.pumpAndSettle();
    expect(store.trash, isEmpty);
    expect(store.notes, hasLength(2));
    expect(find.byType(HistoryScreen), findsOneWidget);

    await tester.tap(find.byTooltip('Eliminar nota').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Eliminar definitivo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(store.trash, hasLength(1));
    await tester.tap(find.byTooltip('Eliminar definitivo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eliminar definitivo'));
    await tester.pumpAndSettle();
    expect(store.trash, isEmpty);
    expect(inHistory(find.text('Compra')), findsNothing);
  });

  testWidgets('counts the lines with content', (tester) async {
    final many = note('Compra', DateTime(2026, 1, 1));
    many.lines = [for (final text in ['pan 5', '', 'café 2']) NoteLine(id: 'x$text', kind: LineKind.text, text: text)];
    await openHistory(tester, notes: [many]);
    expect(inHistory(find.text('2 líneas')), findsOneWidget);
  });

  testWidgets('a long history opens at the newest note, which can be opened', (tester) async {
    final store = await openHistory(
      tester,
      notes: [for (var i = 1; i <= 20; i++) note('Nota $i', DateTime(2026, 1, i))],
    );
    expect(inHistory(find.text('Nota 20')).hitTestable(), findsOneWidget);
    await tester.tap(inHistory(find.text('Nota 20')));
    await tester.pumpAndSettle();
    expect(find.byType(HistoryScreen), findsNothing);
    expect(store.selectedTab, 'Nota 20');
  });
}
