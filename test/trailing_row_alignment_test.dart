import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:notelink/core/store.dart';
import 'package:notelink/main.dart';

void main() {
  testWidgets('the modern style has no lines and even rows', (tester) async {
    await initializeDateFormatting('en');
    SharedPreferences.setMockInitialValues({});
    final store = AppStore();
    await store.load();
    store.hasSeenOnboarding = true;
    store.setAppearance('pro');
    store.createNote();
    final noteId = store.activeNoteId;
    store.ensureLineCount(noteId, 5); // lines 6..9 are trailing placeholder rows
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(value: store, child: const NoteLinkApp()),
    );
    await tester.pumpAndSettle();

    // No line crosses the note, neither under written rows nor empty ones.
    final hairlines = find.byWidgetPredicate(
      (widget) => widget is Container && (widget.constraints?.maxHeight ?? double.infinity) <= 1,
    );
    expect(hairlines, findsNothing);

    // Empty rows keep the rhythm of the written ones.
    final ys = [for (final n in ['5', '6', '7', '8', '9']) tester.getCenter(find.text(n)).dy];
    for (var i = 1; i < ys.length; i++) {
      expect(ys[i] - ys[i - 1], closeTo(44, 2));
    }
    await tester.pump(const Duration(milliseconds: 300));
  });
}
