import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:notelink/core/store.dart';
import 'package:notelink/main.dart';

void main() {
  testWidgets('modern placeholder rows keep the divider at the bottom of the row', (tester) async {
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

    final dividers = find.byWidgetPredicate(
      (widget) =>
          widget is Container &&
          widget.color != null &&
          widget.constraints?.maxHeight == 0.7,
    );
    final count = dividers.evaluate().length;
    expect(count, greaterThanOrEqualTo(9));
    final dividerYs = [for (var i = 0; i < count; i++) tester.getCenter(dividers.at(i)).dy];

    for (final number in ['5', '6', '7', '8', '9']) {
      final numberCenter = tester.getCenter(find.text(number));
      final crossing = dividerYs.where((dy) => (dy - numberCenter.dy).abs() < 8).toList();
      expect(crossing, isEmpty, reason: 'a divider crosses the number $number');
      final below = dividerYs.where((dy) {
        final delta = dy - numberCenter.dy;
        return delta > 16 && delta < 30;
      }).toList();
      expect(below, isNotEmpty, reason: 'the row $number has no divider at its bottom');
    }
    await tester.pump(const Duration(milliseconds: 300));
  });
}
