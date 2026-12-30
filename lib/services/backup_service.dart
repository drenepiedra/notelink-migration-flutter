import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import '../core/models.dart';
import '../core/store.dart';
import '../theme/app_theme.dart' show currentThemeId;
import 'save_file.dart';

const String backupApp = 'notelink';
const int backupVersion = 1;
const int maxBackupChars = 5 * 1024 * 1024;

class BackupException implements Exception {
  final String code; // invalid | version | too-large
  const BackupException(this.code);
}

String backupFileName([DateTime? date]) {
  final d = date ?? DateTime.now();
  String pad(int v) => v.toString().padLeft(2, '0');
  return 'notelink-backup-${d.year}-${pad(d.month)}-${pad(d.day)}-${pad(d.hour)}${pad(d.minute)}.json';
}

String serializeBackup(AppStore store, {String appVersion = '1.0.0'}) {
  final data = store.toJson()
    ..remove('version')
    ..['proTheme'] = store.colorTheme;
  final file = {
    'app': backupApp,
    'version': backupVersion,
    'exportedAt': DateTime.now().toUtc().toIso8601String(),
    'appVersion': appVersion,
    'data': data,
  };
  return const JsonEncoder.withIndent('  ').convert(file);
}

Map<String, dynamic> parseBackup(String text) {
  if (text.length > maxBackupChars) throw const BackupException('too-large');
  if (text.trim().isEmpty) throw const BackupException('invalid');
  dynamic raw;
  try {
    raw = jsonDecode(text);
  } catch (_) {
    throw const BackupException('invalid');
  }
  if (raw is! Map) throw const BackupException('invalid');
  final map = Map<String, dynamic>.from(raw);
  if (map['app'] != backupApp) throw const BackupException('invalid');
  final version = map['version'];
  if (version is! int || version < 1) throw const BackupException('invalid');
  if (version > backupVersion) throw const BackupException('version');
  final data = map['data'];
  if (data is! Map) throw const BackupException('invalid');
  return _parseSnapshot(Map<String, dynamic>.from(data));
}

Map<String, dynamic> _parseSnapshot(Map<String, dynamic> raw) {
  try {
    final links = ((raw['links'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => SavedLink.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    final linkIds = links.map((l) => l.id).toSet();

    final folders = ((raw['folders'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => Folder.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    final folderIds = folders.map((f) => f.id).toSet();

    Note normalizeNote(dynamic value) {
      if (value is! Map) throw const BackupException('invalid');
      final note = Note.fromJson(Map<String, dynamic>.from(value));
      note.lines = note.lines
          .where((line) => line.kind != LineKind.link || linkIds.contains(line.linkId))
          .toList();
      if (note.lines.isEmpty) {
        note.lines.add(NoteLine(id: uid('line'), kind: LineKind.text));
      }
      if (note.folderId != null && !folderIds.contains(note.folderId)) {
        note.folderId = null;
      }
      return note;
    }

    final notes = ((raw['notes'] as List?) ?? const []).map(normalizeNote).toList();
    if (notes.isEmpty) throw const BackupException('invalid');
    if (notes.map((n) => n.id).toSet().length != notes.length) {
      throw const BackupException('invalid');
    }

    final trash = <TrashNote>[];
    for (final item in ((raw['trash'] as List?) ?? const []).whereType<Map>()) {
      trash.add(TrashNote(
        note: normalizeNote(item['note']),
        deletedAt: (item['deletedAt'] as num?)?.toInt() ?? 0,
        index: (item['index'] as num?)?.toInt(),
      ));
    }

    final debts = ((raw['debts'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => Debt.fromJson(Map<String, dynamic>.from(e)))
        .toList();

    final entries = <CalendarEntry>[];
    for (final item in ((raw['calendarEntries'] as List?) ?? const []).whereType<Map>()) {
      final entry = CalendarEntry.fromJson(Map<String, dynamic>.from(item));
      if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(entry.date)) {
        throw const BackupException('invalid');
      }
      if (!RegExp(r'^\d{2}:\d{2}$').hasMatch(entry.time)) {
        throw const BackupException('invalid');
      }
      entries.add(entry);
    }

    final language = (raw['language'] ?? 'en').toString() == 'es' ? 'es' : 'en';
    final appearance = ['classic', 'cards', 'pro'].contains((raw['appearance'] ?? 'classic').toString())
        ? (raw['appearance'] ?? 'classic').toString()
        : 'classic';
    final theme = (raw['colorTheme'] ?? raw['proTheme'] ?? 'auto').toString();
    final colorTheme = currentThemeId(theme);
    final noteIds = notes.map((n) => n.id).toSet();
    final activeNoteId = (raw['activeNoteId'] ?? notes.first.id).toString();
    final selectedTab = (raw['selectedTab'] ?? notes.first.id).toString();

    return {
      'version': 1,
      'notes': notes.map((n) => n.toJson()).toList(),
      'folders': folders.map((f) => f.toJson()).toList(),
      'trash': trash.map((t) => t.toJson()).toList(),
      'links': links.map((l) => l.toJson()).toList(),
      'debts': debts.map((d) => d.toJson()).toList(),
      'calendarEntries': entries.map((e) => e.toJson()).toList(),
      'activeNoteId': noteIds.contains(activeNoteId) ? activeNoteId : notes.first.id,
      'selectedTab': selectedTab == 'clipboard' || noteIds.contains(selectedTab) ? selectedTab : notes.first.id,
      'saveLinksEnabled': raw['saveLinksEnabled'] != false,
      'offlineVoice': raw['offlineVoice'] != false,
      'darkMode': raw['darkMode'] == true,
      'language': language,
      'fontScale': clampFontScale((raw['fontScale'] as num?)?.toDouble() ?? 1),
      'showCents': raw['showCents'] != false,
      'appearance': appearance,
      'colorTheme': colorTheme,
      'hasSeenOnboarding': true,
      // The store validates these when it loads them.
      for (final key in const [
        'currency',
        'numberFormat',
        'monthlyBudget',
        'categoryBudgets',
        'categoryOverrides',
        'shownBudgetAlerts',
      ])
        if (raw[key] != null) key: raw[key],
    };
  } catch (e) {
    if (e is BackupException) rethrow;
    throw const BackupException('invalid');
  }
}

Future<bool> deliverBackupFile(String contents, String filename) => deliverFile(
      Uint8List.fromList(utf8.encode(contents)),
      name: filename,
      mimeType: 'application/json',
    );

Future<String?> pickBackupText() async {
  final file = await FilePicker.pickFile(type: FileType.any);
  if (file == null) return null;
  final length = file.lengthSync();
  if (length != null && length > maxBackupChars) throw const BackupException('too-large');
  return file.xFile.readAsString();
}
