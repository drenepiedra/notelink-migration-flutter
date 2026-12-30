import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:notelink/core/store.dart';
import 'package:notelink/services/backup_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('reads an original NoteLink backup and round-trips it', () async {
    SharedPreferences.setMockInitialValues({});
    final store = AppStore();
    await store.load();

    final original = {
      'app': 'notelink',
      'version': 1,
      'exportedAt': '2026-10-25T10:00:00.000Z',
      'appVersion': '1.0.0',
      'data': {
        'notes': [
          {
            'id': 'note-1',
            'name': 'Octubre',
            'createdAt': 1700000000000,
            'lines': [
              {'id': 'l1', 'kind': 'text', 'text': 'Octubre'},
              {'id': 'l2', 'kind': 'text', 'text': 'Café 3.20 EUR'},
              {'id': 'l3', 'kind': 'text', 'text': 'Total'},
            ],
          },
        ],
        'folders': [
          {'id': 'f1', 'name': 'Casa', 'createdAt': 1700000000000},
        ],
        'trash': [],
        'links': [
          {
            'id': 'link-1',
            'url': 'https://tienda.example.com/zapatillas-running',
            'normalizedUrl': 'https://tienda.example.com/zapatillas-running',
            'title': 'Zapatillas',
            'domain': 'tienda.example.com',
            'price': 59.9,
            'currency': r'$',
            'tint': '#DDEBE5',
            'createdAt': 1700000000000,
            'pinned': true,
          },
        ],
        'debts': [
          {
            'id': 'debt-1',
            'person': 'Ana',
            'note': 'Cena',
            'amount': 20,
            'direction': 'owed',
            'currency': null,
            'settled': false,
            'createdAt': 1700000000000,
          },
        ],
        'calendarEntries': [
          {
            'id': 'entry-1',
            'date': '2026-12-10',
            'kind': 'expense',
            'amount': 12.99,
            'label': 'Netflix',
            'time': '09:00',
            'notify': true,
            'serviceId': 'netflix',
            'recurrence': 'monthly',
            'createdAt': 1700000000000,
          },
        ],
        'activeNoteId': 'note-1',
        'selectedTab': 'note-1',
        'saveLinksEnabled': true,
        'darkMode': true,
        'language': 'es',
        'fontScale': 1,
        'showCents': true,
        'appearance': 'pro',
        'proTheme': 'ocean',
      },
    };

    final data = parseBackup(jsonEncode(original));
    store.replaceAll(data);
    expect(store.notes.length, 1);
    expect(store.notes.first.folderId, null); // folder was not attached to the note
    expect(store.links.single.pinned, true);
    expect(store.links.single.price, 59.9);
    expect(store.debts.single.person, 'Ana');
    expect(store.calendarEntries.single.recurrence, 'monthly');
    expect(store.appearance, 'pro');
    // Ocean is gone since 1.4: its closest theme takes over.
    expect(store.colorTheme, 'noche');
    expect(store.darkMode, true);

    expect(store.offlineVoice, true);

    store.setOfflineVoice(false);
    final exported = serializeBackup(store);
    final reparsed = parseBackup(exported);
    expect(reparsed['offlineVoice'], false);
    expect(reparsed['notes'], isA<List>());
    expect((reparsed['links'] as List).length, 1);
    expect((reparsed['calendarEntries'] as List).length, 1);
  });
}
