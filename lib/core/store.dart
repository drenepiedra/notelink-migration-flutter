import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'calc_settings.dart';
import 'currency.dart';
import 'expense_summary.dart' show splitExpenseLine;
import 'i18n.dart';
import 'models.dart';
import '../theme/app_theme.dart';

const int maxTrash = 50;
const double fontScaleMin = 0.5;
const double fontScaleMax = 1.4;
const double fontScaleStep = 0.1;

double clampFontScale(double value) {
  final clamped = value.clamp(fontScaleMin, fontScaleMax);
  return (clamped * 100).round() / 100;
}

class AppStore extends ChangeNotifier {
  static const String _prefsKey = 'notelink_flutter_state_v1';

  List<Note> notes = [];
  List<Folder> folders = [];
  String activeNoteId = '';
  String selectedTab = 'clipboard'; // 'clipboard' or note id
  List<TrashNote> trash = [];
  List<SavedLink> links = [];
  List<Debt> debts = [];
  List<CalendarEntry> calendarEntries = [];

  bool saveLinksEnabled = true;

  /// Dictate with TinyASR on the phone instead of the system recognizer
  /// (Android only).
  bool offlineVoice = true;
  bool darkMode = false;
  String language = 'en';
  double fontScale = 1;
  bool showCents = true;
  String appearance = 'classic'; // classic | cards | pro
  String colorTheme = 'auto';
  bool hasSeenOnboarding = false;
  bool hasHydrated = false;

  /// Tips not seen yet, each shown once in its place after the onboarding:
  /// 'firstNote' and 'commands' in the notes, 'links' in the clipboard.
  Set<String> pendingTips = {};

  /// 'auto' (from the phone's region) or a currency code such as 'COP'.
  String currency = 'auto';

  /// 'auto' (from the phone's region), 'comma' (1.234,56) or 'dot' (1,234.56).
  String numberFormat = 'auto';

  /// Monthly spending limit for all notes, and per category id.
  double? monthlyBudget;
  Map<String, double> categoryBudgets = {};

  /// Category corrections made by the user: keyword → category id.
  Map<String, String> categoryOverrides = {};

  /// Budget alerts already shown, as 'yyyy-mm:scope:level', so each one
  /// appears once a month.
  Set<String> shownBudgetAlerts = {};

  /// Optional reminder to write down the day's expenses, at 'HH:MM'. It
  /// belongs to this device, so backups do not carry it.
  bool dailyReminder = false;
  String dailyReminderTime = '20:00';

  String? _localeCurrency;
  bool? _localeDecimalComma;

  Timer? _saveTimer;
  SharedPreferences? _prefs;

  AppStrings get strings => AppStrings.of(language);
  bool get isSpanish => language == 'es';
  bool get isModern => appearance == 'pro';
  bool get isCards => appearance == 'cards';

  Note? get activeNote {
    for (final note in notes) {
      if (note.id == activeNoteId) return note;
    }
    return notes.isEmpty ? null : notes.first;
  }

  Note? noteById(String id) {
    for (final note in notes) {
      if (note.id == id) return note;
    }
    return null;
  }

  SavedLink? linkById(String? id) {
    if (id == null) return null;
    for (final link in links) {
      if (link.id == id) return link;
    }
    return null;
  }

  Folder? folderById(String? id) {
    if (id == null) return null;
    for (final folder in folders) {
      if (folder.id == id) return folder;
    }
    return null;
  }

  String get untitled => strings.t('note.untitled');

  Note _freshNote({String? name, List<NoteLine>? lines, String? folderId}) => Note(
        id: uid('note'),
        name: name?.trim().isNotEmpty == true ? name!.trim() : untitled,
        createdAt: DateTime.now().millisecondsSinceEpoch,
        lines: (lines != null && lines.isNotEmpty)
            ? lines
            : [NoteLine(id: uid('line'), kind: LineKind.text)],
        folderId: folderId,
      );

  /// Currency code in use (the user's choice or the phone's region).
  String get effectiveCurrency {
    if (currency != 'auto' && currencies.containsKey(currency)) return currency;
    return _localeCurrency ?? 'USD';
  }

  /// Currency that "automatic" resolves to on this phone.
  String get effectiveCurrencyAuto => _localeCurrency ?? 'USD';

  bool get effectiveDecimalComma {
    if (numberFormat == 'comma') return true;
    if (numberFormat == 'dot') return false;
    return _localeDecimalComma ?? false;
  }

  void _detectLocaleFormats() {
    try {
      final locale = Intl.canonicalizedLocale(Platform.localeName.split('.').first);
      // The formatting data only knows a few regions of each language: for the
      // others (es_CU, es_CO…) it answers with the euro of Spain.
      final region = RegExp(r'_([A-Z]{2})$').firstMatch(locale)?.group(1);
      final code = (region == null ? null : currencyOfCountry(region)) ??
          NumberFormat.simpleCurrency(locale: locale).currencyName;
      if (code != null && currencies.containsKey(code)) _localeCurrency = code;
      _localeDecimalComma = NumberFormat.decimalPattern(locale).symbols.DECIMAL_SEP == ',';
    } catch (_) {
      // Unknown locale: keep USD / 1,234.56.
    }
  }

  void _applyCalcSettings() {
    CalcSettings.defaultCurrency = effectiveCurrency;
    CalcSettings.decimalComma = effectiveDecimalComma;
    CalcSettings.language = language;
  }

  /// With [readOnly] nothing is written, not even the first example note: the
  /// home screen widget reads the notes while the app may be opening.
  Future<void> load({bool readOnly = false}) async {
    language = Platform.localeName.toLowerCase().startsWith('es') ? 'es' : 'en';
    Intl.defaultLocale = language;
    _detectLocaleFormats();
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs!.getString(_prefsKey);
    if (raw == null || raw.trim().isEmpty) {
      _seed();
      _applyCalcSettings();
      hasHydrated = true;
      notifyListeners();
      if (!readOnly) await _persistNow();
      return;
    }
    try {
      final data = jsonDecode(raw);
      if (data is Map) _fromJson(Map<String, dynamic>.from(data));
    } catch (_) {
      _seed();
    }
    if (notes.isEmpty) _seed();
    _normalizeState();
    _applyCalcSettings();
    hasHydrated = true;
    notifyListeners();
  }

  static const List<List<String>> _exampleTexts = [
    ['Ejemplo', 'Alquiler 450', 'Súper 82.50', 'Total'],
    ['Example', 'Rent 450', 'Rice 82.50', 'Total'],
  ];

  static bool _isUntouchedExample(Note note) =>
      _exampleTexts.any((texts) => listEquals(texts, note.lines.map((l) => l.text).toList()));

  void _seed() {
    final now = DateTime.now().millisecondsSinceEpoch;
    final texts = _exampleTexts[language == 'es' ? 0 : 1];
    final note = Note(
      id: uid('note'),
      name: texts.first,
      createdAt: now,
      lines: [for (final text in texts) NoteLine(id: uid('line'), kind: LineKind.text, text: text)],
    );
    notes = [note];
    activeNoteId = note.id;
    selectedTab = note.id;
    folders = [];
    trash = [];
    links = [];
    debts = [];
    calendarEntries = [];
  }

  void _normalizeState() {
    if (notes.isEmpty) {
      _seed();
      return;
    }
    final ids = notes.map((n) => n.id).toSet();
    if (!ids.contains(activeNoteId)) activeNoteId = notes.first.id;
    if (selectedTab != 'clipboard' && !ids.contains(selectedTab)) selectedTab = activeNoteId;
    // The Modern appearance is notes-only: no clipboard/links tab.
    if (appearance == 'pro' && selectedTab == 'clipboard') selectedTab = activeNoteId;
    for (final note in notes) {
      if (note.lines.isEmpty) {
        note.lines.add(NoteLine(id: uid('line'), kind: LineKind.text));
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Persistence
  // ---------------------------------------------------------------------------

  void _changed() {
    _applyCalcSettings();
    notifyListeners();
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 250), _persistNow);
  }

  Future<void> flush() => _persistNow();

  @override
  void dispose() {
    _saveTimer?.cancel();
    super.dispose();
  }

  Future<void> _persistNow() async {
    final prefs = _prefs;
    if (prefs == null) return;
    try {
      await prefs.setString(_prefsKey, jsonEncode(toJson()));
    } catch (_) {
      // Keep the app usable if storage is full/unavailable.
    }
  }

  Map<String, dynamic> toJson() => {
        'version': 1,
        'notes': notes.map((n) => n.toJson()).toList(),
        'folders': folders.map((f) => f.toJson()).toList(),
        'activeNoteId': activeNoteId,
        'selectedTab': selectedTab,
        'trash': trash.map((t) => t.toJson()).toList(),
        'links': links.map((l) => l.toJson()).toList(),
        'debts': debts.map((d) => d.toJson()).toList(),
        'calendarEntries': calendarEntries.map((e) => e.toJson()).toList(),
        'saveLinksEnabled': saveLinksEnabled,
        'offlineVoice': offlineVoice,
        'darkMode': darkMode,
        'language': language,
        'fontScale': fontScale,
        'showCents': showCents,
        'appearance': appearance,
        'colorTheme': colorTheme,
        'hasSeenOnboarding': hasSeenOnboarding,
        'pendingTips': pendingTips.toList(),
        'currency': currency,
        'numberFormat': numberFormat,
        if (monthlyBudget != null) 'monthlyBudget': monthlyBudget,
        'categoryBudgets': categoryBudgets,
        'categoryOverrides': categoryOverrides,
        'shownBudgetAlerts': shownBudgetAlerts.toList(),
        'dailyReminder': dailyReminder,
        'dailyReminderTime': dailyReminderTime,
      };

  void _fromJson(Map<String, dynamic> data) {
    notes = ((data['notes'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => Note.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    folders = ((data['folders'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => Folder.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    trash = ((data['trash'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => TrashNote.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    links = ((data['links'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => SavedLink.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    debts = ((data['debts'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => Debt.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    calendarEntries = ((data['calendarEntries'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => CalendarEntry.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    activeNoteId = (data['activeNoteId'] ?? '').toString();
    selectedTab = (data['selectedTab'] ?? 'clipboard').toString();
    saveLinksEnabled = data['saveLinksEnabled'] != false;
    offlineVoice = data['offlineVoice'] != false;
    darkMode = data['darkMode'] == true;
    final loadedLanguage = (data['language'] ?? 'en').toString();
    language = loadedLanguage == 'es' ? 'es' : 'en';
    fontScale = clampFontScale((data['fontScale'] as num?)?.toDouble() ?? 1);
    showCents = data['showCents'] != false;
    final loadedAppearance = (data['appearance'] ?? 'classic').toString();
    appearance = ['classic', 'cards', 'pro'].contains(loadedAppearance) ? loadedAppearance : 'classic';
    final loadedTheme = (data['colorTheme'] ?? data['proTheme'] ?? 'auto').toString();
    colorTheme = currentThemeId(loadedTheme);
    // Older saves could hold a dark palette while darkMode was false (or the
    // other way around), which made the app look broken after a restart.
    if (colorTheme != 'auto') darkMode = isDarkPalette(colorTheme);
    hasSeenOnboarding = data['hasSeenOnboarding'] == true;
    pendingTips = {
      if (data['pendingTips'] is List)
        for (final e in data['pendingTips'] as List) e.toString(),
    };
    final loadedCurrency = (data['currency'] ?? 'auto').toString().toUpperCase();
    currency = currencies.containsKey(loadedCurrency) ? loadedCurrency : 'auto';
    final loadedFormat = (data['numberFormat'] ?? 'auto').toString();
    numberFormat = ['auto', 'comma', 'dot'].contains(loadedFormat) ? loadedFormat : 'auto';
    monthlyBudget = (data['monthlyBudget'] as num?)?.toDouble();
    categoryBudgets = _doubleMap(data['categoryBudgets']);
    categoryOverrides = {
      if (data['categoryOverrides'] is Map)
        for (final e in (data['categoryOverrides'] as Map).entries) e.key.toString(): e.value.toString(),
    };
    shownBudgetAlerts = {
      if (data['shownBudgetAlerts'] is List)
        for (final e in data['shownBudgetAlerts'] as List) e.toString(),
    };
    // Missing in backups: restoring one keeps this device's reminder.
    if (data['dailyReminder'] is bool) dailyReminder = data['dailyReminder'] as bool;
    final time = data['dailyReminderTime'];
    if (time is String && RegExp(r'^\d{2}:\d{2}$').hasMatch(time)) dailyReminderTime = time;
    Intl.defaultLocale = language;
  }

  static Map<String, double> _doubleMap(dynamic raw) {
    final out = <String, double>{};
    if (raw is Map) {
      for (final e in raw.entries) {
        final v = e.value;
        if (v is num && v > 0) out[e.key.toString()] = v.toDouble();
      }
    }
    return out;
  }

  /// Replaces all user data from a validated backup snapshot (original app
  /// backup files are accepted too).
  void replaceAll(Map<String, dynamic> data) {
    _fromJson(data);
    if (notes.isEmpty) _seed();
    _normalizeState();
    hasSeenOnboarding = true;
    _changed();
  }

  // ---------------------------------------------------------------------------
  // Tabs and notes
  // ---------------------------------------------------------------------------

  void selectTab(String tab) {
    final target = tab == 'clipboard' && isModern ? activeNoteId : tab;
    selectedTab = target;
    if (target != 'clipboard') activeNoteId = target;
    _changed();
  }

  void createNote() {
    final note = _freshNote();
    notes = [...notes, note];
    activeNoteId = note.id;
    selectedTab = note.id;
    _changed();
  }

  String addNote({required String name, required List<NoteLine> lines, String? folderId}) {
    final note = _freshNote(name: name, lines: lines, folderId: folderId);
    notes = [...notes, note];
    activeNoteId = note.id;
    selectedTab = note.id;
    _changed();
    return note.id;
  }

  bool _noteHasContent(Note note) =>
      note.lines.any((line) => line.kind == LineKind.link || line.text.trim().isNotEmpty);

  void deleteNote(String noteId) {
    final index = notes.indexWhere((n) => n.id == noteId);
    if (index < 0) return;
    final target = notes[index];
    if (_noteHasContent(target)) {
      trash = [TrashNote(note: target, deletedAt: DateTime.now().millisecondsSinceEpoch, index: index), ...trash];
      if (trash.length > maxTrash) trash = trash.sublist(0, maxTrash);
    }
    final remaining = notes.where((n) => n.id != noteId).toList();
    if (remaining.isEmpty) {
      final note = _freshNote();
      notes = [note];
      activeNoteId = note.id;
      selectedTab = note.id;
    } else {
      notes = remaining;
      final fallback = remaining.last.id;
      if (activeNoteId == noteId) activeNoteId = fallback;
      if (selectedTab == noteId) selectedTab = fallback;
    }
    _changed();
  }

  void restoreNote(String noteId) {
    final index = trash.indexWhere((t) => t.note.id == noteId);
    if (index < 0) return;
    final entry = trash[index];
    var position = entry.index ?? notes.length;
    if (position < 0) position = 0;
    if (position > notes.length) position = notes.length;
    final restored = [...notes]..insert(position, entry.note);
    notes = restored;
    trash = [...trash]..removeAt(index);
    activeNoteId = entry.note.id;
    selectedTab = entry.note.id;
    _changed();
  }

  void deleteNoteForever(String noteId) {
    trash = trash.where((t) => t.note.id != noteId).toList();
    _changed();
  }

  void setLineText(String noteId, String lineId, String text) {
    final note = noteById(noteId);
    if (note == null) return;
    final target = note.lines.where((l) => l.id == lineId).firstOrNull;
    if (target == null) return;
    if (target.kind == LineKind.text && target.pinned) return;
    target.text = text;
    if (target.createdAt == null && text.trim().isNotEmpty) {
      target.createdAt = DateTime.now().millisecondsSinceEpoch;
    }
    if (note.lines.isNotEmpty && note.lines.first.id == lineId) {
      note.name = text.trim().isEmpty ? untitled : text.trim();
    }
    _changed();
  }

  String? insertLineAfter(String noteId, String lineId, [String text = '']) {
    final note = noteById(noteId);
    if (note == null) return null;
    final index = note.lines.indexWhere((l) => l.id == lineId);
    final newLine = NoteLine(
      id: uid('line'),
      kind: LineKind.text,
      text: text,
      createdAt: text.trim().isEmpty ? null : DateTime.now().millisecondsSinceEpoch,
    );
    note.lines.insert(index + 1, newLine);
    _changed();
    return newLine.id;
  }

  String? ensureLineCount(String noteId, int count) {
    final note = noteById(noteId);
    if (note == null) return null;
    final target = count < 1 ? 1 : count;
    while (note.lines.length < target) {
      note.lines.add(NoteLine(id: uid('line'), kind: LineKind.text));
    }
    _changed();
    return target - 1 < note.lines.length ? note.lines[target - 1].id : null;
  }

  void deleteLine(String noteId, String lineId) {
    final note = noteById(noteId);
    if (note == null) return;
    final target = note.lines.where((l) => l.id == lineId).firstOrNull;
    if (target != null && target.kind == LineKind.text && target.pinned) return;
    note.lines.removeWhere((l) => l.id == lineId);
    _changed();
  }

  void deleteLines(String noteId, Iterable<String> lineIds) {
    final note = noteById(noteId);
    if (note == null) return;
    final ids = lineIds.toSet();
    note.lines.removeWhere((l) => ids.contains(l.id) && !(l.kind == LineKind.text && l.pinned));
    if (note.lines.isEmpty) {
      note.lines.add(NoteLine(id: uid('line'), kind: LineKind.text));
    }
    _changed();
  }

  void toggleLinePin(String noteId, String lineId) {
    final note = noteById(noteId);
    if (note == null) return;
    final line = note.lines.where((l) => l.id == lineId).firstOrNull;
    if (line == null || line.kind != LineKind.text) return;
    line.pinned = !line.pinned;
    _changed();
  }

  void toggleSectionCollapsed(String noteId, String lineId) {
    final note = noteById(noteId);
    if (note == null) return;
    final line = note.lines.where((l) => l.id == lineId).firstOrNull;
    if (line == null || line.kind != LineKind.text) return;
    line.collapsed = !line.collapsed;
    _changed();
  }

  bool insertLinkLine(String noteId, String linkId) {
    final note = noteById(noteId);
    if (note == null) return false;
    final newLine = NoteLine(
      id: uid('line'),
      kind: LineKind.link,
      linkId: linkId,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
    final lastWritten = _findLastWrittenIndex(note.lines);
    var insertAt = lastWritten + 1 < 1 ? 1 : lastWritten + 1;
    if (lastWritten >= 0) {
      final target = note.lines[lastWritten];
      if (target.isText && isTotalText(target.text) && lastWritten != 1) {
        insertAt = lastWritten;
      }
    }
    note.lines.insert(insertAt, newLine);
    _changed();
    return true;
  }

  String? insertTotalLine(String noteId) {
    final note = noteById(noteId);
    if (note == null) return null;
    final newLine = NoteLine(id: uid('line'), kind: LineKind.text, text: strings.t('keys.total'));
    final insertAt = _findLastWrittenIndex(note.lines) + 1;
    note.lines.insert(insertAt < 1 ? 1 : insertAt, newLine);
    _changed();
    return newLine.id;
  }

  /// Adds a regular text line after the last written line (before a trailing
  /// Total, keeping the title first). Used by the receipt scanner.
  String? insertTextLine(String noteId, String text, {String? id, int? createdAt}) {
    final note = noteById(noteId);
    if (note == null) return null;
    final newLine = NoteLine(
      id: id ?? uid('line'),
      kind: LineKind.text,
      text: text,
      createdAt: createdAt ?? DateTime.now().millisecondsSinceEpoch,
    );
    final lastWritten = _findLastWrittenIndex(note.lines);
    var insertAt = lastWritten + 1;
    if (lastWritten >= 0) {
      final target = note.lines[lastWritten];
      if (target.isText && isTotalText(target.text) && lastWritten != 1) {
        insertAt = lastWritten;
      }
    }
    if (insertAt < 1) insertAt = 1;
    if (insertAt > note.lines.length) insertAt = note.lines.length;
    note.lines.insert(insertAt, newLine);
    _changed();
    return newLine.id;
  }

  int _findLastWrittenIndex(List<NoteLine> lines) {
    bool written(NoteLine l) => l.kind == LineKind.link || l.text.trim().isNotEmpty;
    for (var i = lines.length - 1; i >= 0; i--) {
      if (written(lines[i])) return i;
    }
    return -1;
  }

  // A tiny direct check to avoid importing the evaluator cycle in the store.
  bool isTotalText(String text) => RegExp(r'^\s*total\b', caseSensitive: false).hasMatch(text);

  // ---------------------------------------------------------------------------
  // Folders
  // ---------------------------------------------------------------------------

  String? addFolder(String rawName) {
    final name = rawName.trim();
    if (name.isEmpty) return null;
    final existing = folders.where((f) => f.name.toLowerCase() == name.toLowerCase()).firstOrNull;
    if (existing != null) return existing.id;
    final folder = Folder(id: uid('folder'), name: name, createdAt: DateTime.now().millisecondsSinceEpoch);
    folders = [...folders, folder];
    _changed();
    return folder.id;
  }

  void renameFolder(String folderId, String rawName) {
    final name = rawName.trim();
    if (name.isEmpty) return;
    final folder = folderById(folderId);
    if (folder == null) return;
    folder.name = name;
    _changed();
  }

  void deleteFolder(String folderId) {
    folders = folders.where((f) => f.id != folderId).toList();
    for (final note in notes) {
      if (note.folderId == folderId) note.folderId = null;
    }
    for (final item in trash) {
      if (item.note.folderId == folderId) item.note.folderId = null;
    }
    _changed();
  }

  void setNoteFolder(String noteId, String? folderId) {
    final note = noteById(noteId);
    if (note == null) return;
    if (folderId != null && folderById(folderId) == null) return;
    note.folderId = folderId;
    _changed();
  }

  // ---------------------------------------------------------------------------
  // Links
  // ---------------------------------------------------------------------------

  SavedLink? addLink({
    required String url,
    required String normalizedUrl,
    required String title,
    required String domain,
    String? imageUrl,
    double? price,
    String? currency,
    String? tint,
  }) {
    if (links.any((l) => l.normalizedUrl == normalizedUrl)) return null;
    final saved = SavedLink(
      id: uid('link'),
      url: url,
      normalizedUrl: normalizedUrl,
      title: title,
      domain: domain,
      imageUrl: imageUrl,
      price: price,
      currency: currency,
      tint: tint ?? tintFor(normalizedUrl),
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
    links = [saved, ...links];
    _changed();
    return saved;
  }

  void deleteLink(String linkId) {
    links = links.where((l) => l.id != linkId).toList();
    for (final note in notes) {
      note.lines.removeWhere((l) => l.kind == LineKind.link && l.linkId == linkId);
    }
    _changed();
  }

  void updateLink(String linkId, {String? title, String? imageUrl, double? price, String? currency}) {
    final link = linkById(linkId);
    if (link == null) return;
    if (title != null) link.title = title;
    if (imageUrl != null) link.imageUrl = imageUrl;
    if (price != null) link.price = price;
    if (currency != null) link.currency = currency;
    _changed();
  }

  void clearLinkPrice(String linkId) {
    final link = linkById(linkId);
    if (link == null) return;
    link.price = null;
    link.currency = null;
    _changed();
  }

  void toggleLinkPin(String linkId) {
    final link = linkById(linkId);
    if (link == null) return;
    link.pinned = !link.pinned;
    _changed();
  }

  // ---------------------------------------------------------------------------
  // Debts
  // ---------------------------------------------------------------------------

  String addDebt({
    required String person,
    required String note,
    required double amount,
    required String direction,
    String? currency,
    bool settled = false,
  }) {
    final debt = Debt(
      id: uid('debt'),
      person: person,
      note: note,
      amount: amount,
      direction: direction,
      currency: currency,
      settled: settled,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
    debts = [debt, ...debts];
    _changed();
    return debt.id;
  }

  void toggleDebtSettled(String debtId) {
    final debt = debts.where((d) => d.id == debtId).firstOrNull;
    if (debt == null) return;
    debt.settled = !debt.settled;
    _changed();
  }

  void deleteDebt(String debtId) {
    debts = debts.where((d) => d.id != debtId).toList();
    _changed();
  }

  void updateDebt(String debtId, {double? amount, bool? settled}) {
    final debt = debts.where((d) => d.id == debtId).firstOrNull;
    if (debt == null) return;
    if (amount != null) debt.amount = amount;
    if (settled != null) debt.settled = settled;
    _changed();
  }

  // ---------------------------------------------------------------------------
  // Calendar
  // ---------------------------------------------------------------------------

  String addCalendarEntry({
    required String date,
    required String kind,
    required double amount,
    required String label,
    required String time,
    required bool notify,
    String? serviceId,
    String? recurrence,
  }) {
    final entry = CalendarEntry(
      id: uid('entry'),
      date: date,
      kind: kind,
      amount: amount,
      label: label,
      time: time,
      notify: notify,
      serviceId: serviceId,
      recurrence: recurrence,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
    calendarEntries = [entry, ...calendarEntries];
    _changed();
    return entry.id;
  }

  void updateCalendarEntry(String entryId, CalendarEntry updated) {
    final index = calendarEntries.indexWhere((e) => e.id == entryId);
    if (index < 0) return;
    calendarEntries = [...calendarEntries]..[index] = updated;
    _changed();
  }

  void deleteCalendarEntry(String entryId) {
    calendarEntries = calendarEntries.where((e) => e.id != entryId).toList();
    _changed();
  }

  // ---------------------------------------------------------------------------
  // Preferences
  // ---------------------------------------------------------------------------

  void setOfflineVoice(bool value) {
    offlineVoice = value;
    _changed();
  }

  void setSaveLinksEnabled(bool value) {
    saveLinksEnabled = value;
    _changed();
  }

  void setDarkMode(bool value) {
    darkMode = value;
    // A fixed Pro palette carries its own brightness. Toggling the switch
    // falls back to "auto" so the change is always visible instead of the
    // palette silently overriding it (the old mode-conflict bug).
    if (colorTheme != 'auto') colorTheme = 'auto';
    _changed();
  }

  void setLanguage(String value) {
    language = value == 'es' ? 'es' : 'en';
    Intl.defaultLocale = language;
    _changed();
  }

  void setFontScale(double value) {
    fontScale = clampFontScale(value);
    _changed();
  }

  void setShowCents(bool value) {
    showCents = value;
    _changed();
  }

  void setAppearance(String value) {
    if (!['classic', 'cards', 'pro'].contains(value)) return;
    appearance = value;
    // Modern is notes-only, so leaving the links tab selects the active note.
    if (value == 'pro' && selectedTab == 'clipboard') selectedTab = activeNoteId;
    _changed();
  }

  void setColorTheme(String value) {
    if (!paletteIds.contains(value)) return;
    colorTheme = value;
    // Keep darkMode in sync with the chosen palette so the switch, the status
    // bar and the system navigation bar all agree with what is on screen.
    if (value != 'auto') darkMode = isDarkPalette(value);
    _changed();
  }

  void setCurrency(String value) {
    final code = value.toUpperCase();
    currency = currencies.containsKey(code) ? code : 'auto';
    _changed();
  }

  void setNumberFormat(String value) {
    numberFormat = ['auto', 'comma', 'dot'].contains(value) ? value : 'auto';
    _changed();
  }

  void setDailyReminder(bool enabled, {String? time}) {
    dailyReminder = enabled;
    if (time != null) dailyReminderTime = time;
    _changed();
  }

  void setMonthlyBudget(double? value) {
    monthlyBudget = value != null && value > 0 ? value : null;
    shownBudgetAlerts.removeWhere((k) => k.contains(':all:'));
    _changed();
  }

  void setCategoryBudget(String categoryId, double? value) {
    if (value == null || value <= 0) {
      categoryBudgets.remove(categoryId);
    } else {
      categoryBudgets[categoryId] = value;
    }
    shownBudgetAlerts.removeWhere((k) => k.contains(':$categoryId:'));
    _changed();
  }

  void setCategoryOverride(String keyword, String categoryId) {
    final key = keyword.trim().toLowerCase();
    if (key.isEmpty) return;
    categoryOverrides[key] = categoryId;
    _changed();
  }

  void removeCategoryOverride(String keyword) {
    if (categoryOverrides.remove(keyword) != null) _changed();
  }

  /// Records a budget alert; returns false when it was already shown.
  bool markBudgetAlert(String key) {
    if (shownBudgetAlerts.contains(key)) return false;
    shownBudgetAlerts.add(key);
    if (shownBudgetAlerts.length > 200) {
      shownBudgetAlerts = shownBudgetAlerts.skip(shownBudgetAlerts.length - 200).toSet();
    }
    _changed();
    return true;
  }

  /// Replaces one line with several (used to split "almuerzo 12 y taxi 8").
  List<String> splitLine(String noteId, String lineId, List<String> parts) {
    final note = noteById(noteId);
    if (note == null || parts.length < 2) return const [];
    final index = note.lines.indexWhere((l) => l.id == lineId);
    if (index < 1) return const [];
    final original = note.lines[index];
    final created = original.createdAt ?? DateTime.now().millisecondsSinceEpoch;
    original.text = parts.first;
    original.createdAt = created;
    final ids = <String>[original.id];
    var at = index + 1;
    for (final part in parts.skip(1)) {
      final line = NoteLine(id: uid('line'), kind: LineKind.text, text: part, createdAt: created);
      note.lines.insert(at++, line);
      ids.add(line.id);
    }
    _changed();
    return ids;
  }

  /// Adds an expense written on the home screen widget to the active note, one
  /// line per expense ("almuerzo 12 y taxi 8"). Its [id] is kept in the lines,
  /// so receiving the same one twice changes nothing.
  /// With [save] off it only changes this copy in memory.
  void addWidgetExpense({required String id, required String text, required int createdAt, bool save = true}) {
    final note = activeNote;
    if (note == null || text.trim().isEmpty) return;
    if (notes.any((n) => n.lines.any((l) => l.id == id))) return;
    for (final (i, part) in (splitExpenseLine(text) ?? [text.trim()]).indexed) {
      insertTextLine(note.id, part, id: i == 0 ? id : '$id-$i', createdAt: createdAt);
    }
    if (!save) _saveTimer?.cancel();
  }

  /// Transient request (not saved) to open the active note on a new line,
  /// from the "Add expense" shortcut. 'type' or 'voice'.
  String? pendingQuickAdd;

  void requestQuickAdd(String mode) {
    pendingQuickAdd = mode;
    if (selectedTab == 'clipboard' || noteById(selectedTab) == null) {
      selectedTab = activeNote?.id ?? selectedTab;
    }
    notifyListeners();
  }

  String? takeQuickAdd() {
    final mode = pendingQuickAdd;
    pendingQuickAdd = null;
    return mode;
  }

  /// Writes the expenses typed in the onboarding (line id → text) as a note
  /// and returns its id, or null when there is nothing to keep yet.
  ///
  /// It can be called again with the returned [noteId] after an edit: only
  /// the onboarding's own lines change, so scanned lines are kept.
  String? saveOnboardingNote({
    String? noteId,
    required String title,
    required Map<String, String> lines,
    required bool replaceExample,
  }) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final written = [
      for (final e in lines.entries)
        if (e.value.trim().isNotEmpty)
          NoteLine(id: e.key, kind: LineKind.text, text: e.value.trim(), createdAt: now),
    ];
    final existing = noteId == null ? null : noteById(noteId);
    if (existing != null) {
      if (existing.lines.isNotEmpty && existing.lines.first.text == existing.name) {
        existing.lines.first.text = title;
        existing.name = title;
      }
      existing.lines.removeWhere((l) => lines.containsKey(l.id));
      existing.lines.insertAll(existing.lines.isEmpty ? 0 : 1, written);
      _changed();
      return existing.id;
    }
    if (written.isEmpty) return null;
    final note = _freshNote(name: title, lines: [
      NoteLine(id: uid('line'), kind: LineKind.text, text: title, createdAt: now),
      ...written,
      NoteLine(id: uid('line'), kind: LineKind.text, text: strings.t('keys.total')),
      NoteLine(id: uid('line'), kind: LineKind.text),
    ]);
    notes = [
      for (final n in notes)
        if (!replaceExample || !_isUntouchedExample(n)) n,
      note,
    ];
    activeNoteId = note.id;
    selectedTab = note.id;
    _changed();
    return note.id;
  }

  /// Leaves the onboarding, opening the note written in it (if any).
  void finishOnboarding({String? noteId}) {
    if (noteId != null && noteById(noteId) != null) {
      activeNoteId = noteId;
      selectedTab = noteId;
    }
    hasSeenOnboarding = true;
    pendingTips = {'firstNote', 'commands', 'links'};
    _changed();
  }

  void dismissTip(String id) {
    if (pendingTips.remove(id)) _changed();
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
