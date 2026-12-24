import 'package:quick_actions/quick_actions.dart';
import 'summary_screen.dart';
import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/evaluator.dart';
import '../core/models.dart';
import '../core/note_calc.dart';
import '../core/platform.dart';
import '../core/store.dart';
import '../services/home_widget.dart';
import '../services/link_metadata.dart';
import '../theme/app_theme.dart';
import '../widgets/cards_view.dart';
import '../widgets/clipboard_view.dart';
import '../widgets/common.dart';
import '../widgets/desktop_page.dart';
import '../widgets/link_sheets.dart';
import '../widgets/note_editor.dart';
import '../widgets/settings_sheet.dart';
import '../widgets/update_dialog.dart';
import 'calendar_screen.dart';
import 'commands_screen.dart';
import 'debts_screen.dart';
import 'history_screen.dart';
import 'receipt_scanner_screen.dart';
import 'search_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

/// `flutter test` sets this environment variable. Clipboard polling timers
/// would outlive widget tests, so they are skipped there.
final bool _kFlutterTestMode = Platform.environment.containsKey('FLUTTER_TEST');

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late final AppStore _store;
  late PageController _pages;
  String _lastSelectedTab = '';
  Set<String>? _selectedLines;
  bool _clipBusy = false;
  bool _priceOpen = false;
  bool _sidebarOpen = true;
  String? _lastClipboard;
  Timer? _clipboardRetry;
  Timer? _clipboardPoll;
  Timer? _updateCheck;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _store = context.read<AppStore>();
    _lastSelectedTab = _store.selectedTab;
    _pages = PageController(initialPage: _indexFor(_store));
    _store.addListener(_onStoreChanged);
    _syncClipboardPolling();
    _setUpQuickActions();
    if (isDesktop) HardwareKeyboard.instance.addHandler(_onKey);
    _scheduleUpdateCheck(const Duration(seconds: 4));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkClipboard();
      _clipboardFocusRetries();
    });
  }

  /// Long-press shortcuts on the app icon: "Add expense", "Dictate expense"
  /// and "Monthly summary".
  void _setUpQuickActions() {
    if (_kFlutterTestMode || !Platform.isAndroid && !Platform.isIOS) return;
    final actions = const QuickActions();
    actions.initialize((type) {
      if (!mounted) return;
      switch (type) {
        case 'add_expense':
          _store.requestQuickAdd('type');
        case 'voice_expense':
          _store.requestQuickAdd('voice');
        case 'summary':
          Navigator.of(context).push(appRoute(const SummaryScreen()));
      }
    });
    _updateQuickActionLabels();
  }

  /// The computer apps are not in a store, so they look for new versions
  /// themselves: shortly after opening and, if left open, twice a day.
  void _scheduleUpdateCheck(Duration wait) {
    if (_kFlutterTestMode || !isDesktop) return;
    _updateCheck = Timer(wait, () async {
      await checkForUpdates(context);
      if (mounted) _scheduleUpdateCheck(const Duration(hours: 12));
    });
  }

  String _quickActionsLanguage = '';

  void _updateQuickActionLabels() {
    if (_kFlutterTestMode || !Platform.isAndroid && !Platform.isIOS) return;
    if (_quickActionsLanguage == _store.language) return;
    _quickActionsLanguage = _store.language;
    final t = _store.strings;
    const QuickActions().setShortcutItems([
      ShortcutItem(type: 'add_expense', localizedTitle: t.t('money.quickAdd')),
      ShortcutItem(type: 'voice_expense', localizedTitle: t.t('money.voice')),
      ShortcutItem(type: 'summary', localizedTitle: t.t('money.summary')),
    ]).ignore();
  }

  @override
  void dispose() {
    _clipboardRetry?.cancel();
    _clipboardPoll?.cancel();
    _updateCheck?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    HardwareKeyboard.instance.removeHandler(_onKey);
    _store.removeListener(_onStoreChanged);
    _pages.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Coming back from another app (e.g. a store) is the most common moment
      // to have a fresh link in the clipboard.
      _syncClipboardPolling();
      _checkClipboard();
      _clipboardFocusRetries();
      unawaited(HomeWidgetService.receive(_store));
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      _clipboardRetry?.cancel();
      _clipboardRetry = null;
      _clipboardPoll?.cancel();
      _clipboardPoll = null;
      unawaited(_store.flush());
      unawaited(HomeWidgetService.push(_store));
    }
  }

  /// Android can refuse clipboard reads for a few milliseconds after the app
  /// regains focus, so re-check once shortly after resuming.
  void _clipboardFocusRetries() {
    if (_kFlutterTestMode) return;
    _clipboardRetry?.cancel();
    _clipboardRetry = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      _checkClipboard();
    });
  }

  /// While the Clipboard tab is visible and the app is in the foreground,
  /// poll often enough that a copied link shows up right away.
  void _syncClipboardPolling() {
    final shouldPoll = !_kFlutterTestMode &&
        !_store.isModern &&
        _store.selectedTab == 'clipboard' &&
        _store.saveLinksEnabled;
    if (!shouldPoll) {
      _clipboardPoll?.cancel();
      _clipboardPoll = null;
      return;
    }
    _clipboardPoll ??= Timer.periodic(const Duration(milliseconds: 1200), (_) {
      if (!mounted) return;
      if (_store.isModern || _store.selectedTab != 'clipboard' || !_store.saveLinksEnabled) return;
      _checkClipboard();
    });
  }

  /// The Modern appearance is notes-only, so the links/clipboard tab only
  /// exists in Classic and Cards.
  List<String> _tabsFor(AppStore store) => store.isModern
      ? store.notes.map((n) => n.id).toList()
      : ['clipboard', ...store.notes.map((n) => n.id)];

  int _indexFor(AppStore store) {
    final tabs = _tabsFor(store);
    final index = tabs.indexOf(store.selectedTab);
    return index < 0 ? 0 : index;
  }

  void _onStoreChanged() {
    _updateQuickActionLabels();
    final target = _indexFor(_store);
    if (_lastSelectedTab != _store.selectedTab) {
      _lastSelectedTab = _store.selectedTab;
      if (mounted) setState(() => _selectedLines = null);
      if (_store.selectedTab == 'clipboard') {
        _checkClipboard();
        _clipboardFocusRetries();
      }
    }
    _syncClipboardPolling();
    if (!_pages.hasClients) return;
    final current = _pages.page?.round();
    if (current == target) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_pages.hasClients) return;
      final now = _pages.page?.round();
      if (now != target) {
        _pages.animateToPage(target, duration: const Duration(milliseconds: 250), curve: Curves.easeOutCubic);
      }
    });
  }

  void _selectTab(String tab) {
    if (_store.selectedTab == tab) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _selectedLines = null);
    _store.selectTab(tab);
  }

  void _onPageChanged(int index) {
    final tabs = _tabsFor(_store);
    if (index < 0 || index >= tabs.length) return;
    final tab = tabs[index];
    if (_store.selectedTab == tab) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _selectedLines = null);
    _store.selectTab(tab);
  }

  /// The drawer is a menu, not a form: opening it must always dismiss the
  /// keyboard so it does not cover the options.
  void _openDrawer() {
    if (_isWide) {
      setState(() => _sidebarOpen = !_sidebarOpen);
      return;
    }
    FocusScope.of(context).unfocus();
    FocusManager.instance.primaryFocus?.unfocus();
    SystemChannels.textInput.invokeMethod<void>('TextInput.hide').ignore();
    _scaffoldKey.currentState?.openDrawer();
  }

  /// Big computer windows show the menu as a fixed side panel.
  bool get _isWide => isDesktop && MediaQuery.sizeOf(context).width >= 860;

  void _closeDrawer() {
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) Navigator.pop(context);
  }

  Widget _withSidebar(Widget? sidebar, Widget content) => Row(
        children: [
          ?sidebar,
          Expanded(child: content),
        ],
      );

  /// Keyboard shortcuts of the computer app. A global handler is used because
  /// they must work even when no line has the focus.
  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent || !mounted) return false;
    if (!(ModalRoute.of(context)?.isCurrent ?? false)) return false;
    final keyboard = HardwareKeyboard.instance;
    final key = event.logicalKey;
    if (keyboard.isControlPressed && key == LogicalKeyboardKey.tab) {
      final tabs = _tabsFor(_store);
      final step = keyboard.isShiftPressed ? -1 : 1;
      _selectTab(tabs[(_indexFor(_store) + step) % tabs.length]);
      return true;
    }
    // AltGr arrives as Ctrl+Alt on Windows: it types symbols, not shortcuts.
    if (keyboard.isAltPressed || keyboard.isShiftPressed) return false;
    if (!(Platform.isMacOS ? keyboard.isMetaPressed : keyboard.isControlPressed)) return false;
    void open(Widget screen) {
      FocusManager.instance.primaryFocus?.unfocus();
      Navigator.of(context).push(appRoute(screen));
    }

    if (key == LogicalKeyboardKey.keyN) {
      _store.createNote();
    } else if (key == LogicalKeyboardKey.keyE) {
      _store.requestQuickAdd('type');
    } else if (key == LogicalKeyboardKey.keyD) {
      _store.requestQuickAdd('voice');
    } else if (key == LogicalKeyboardKey.keyF) {
      open(const SearchScreen());
    } else if (key == LogicalKeyboardKey.keyR) {
      open(const SummaryScreen());
    } else if (key == LogicalKeyboardKey.keyB) {
      _openDrawer();
    } else if (key == LogicalKeyboardKey.keyW) {
      if (_store.selectedTab != 'clipboard') _store.deleteNote(_store.selectedTab);
    } else if (key == LogicalKeyboardKey.comma) {
      showSettingsSheet(context);
    } else {
      return false;
    }
    return true;
  }

  Future<void> _checkClipboard() async {
    if (_clipBusy) return;
    final store = _store;
    // Links belong to Classic/Cards only.
    if (store.isModern || !store.saveLinksEnabled) return;
    String? text;
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      text = data?.text?.trim();
    } catch (_) {
      return;
    }
    if (text == null || text.isEmpty) return;
    if (text == _lastClipboard) return;
    final normalized = extractUrlFromText(text);
    if (normalized == null) return;
    if (store.links.any((l) => l.normalizedUrl == normalized)) {
      _lastClipboard = text;
      return;
    }
    _clipBusy = true;
    try {
      final domain = domainOf(normalized);
      final domainTitle = cleanTitle(null, domain);
      final saved = store.addLink(
        url: normalized,
        normalizedUrl: normalized,
        title: domainTitle,
        domain: domain,
        tint: tintFor(normalized),
      );
      if (saved == null) return;
      _lastClipboard = text;
      unawaited(resolveLinkMetadata(normalized).then((meta) {
        final current = store.linkById(saved.id);
        if (current == null || current.normalizedUrl != normalized) return;
        store.updateLink(
          saved.id,
          title: meta.title,
          imageUrl: meta.imageUrl,
          price: meta.price,
          currency: meta.currency,
        );
        if (meta.price != null && store.selectedTab != 'clipboard' && mounted) {
          final fresh = store.linkById(saved.id);
          if (fresh != null) _openPriceSheet(fresh);
        }
      }).catchError((_) {}));
    } finally {
      _clipBusy = false;
    }
  }

  void _openPriceSheet(SavedLink link) {
    if (_priceOpen || !mounted || link.price == null) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? false)) return;
    final note = _store.activeNote;
    if (note == null) return;
    final linksById = {for (final item in _store.links) item.id: item};
    final calc = computeNote(note, linksById);
    final beforeTotal = calc.spent ?? 0;
    final afterTotal = ((beforeTotal + link.price!) * 100).round() / 100;
    final beforeBalance = calc.balance;
    final afterBalance = beforeBalance != null ? ((beforeBalance - link.price!) * 100).round() / 100 : null;
    _priceOpen = true;
    showPriceSheet(
      context,
      link: link,
      beforeTotal: beforeTotal,
      afterTotal: afterTotal,
      beforeBalance: beforeBalance,
      afterBalance: afterBalance,
      currency: calc.currency,
    ).whenComplete(() => _priceOpen = false);
  }

  void _startSelection(String lineId) {
    HapticFeedback.selectionClick();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _selectedLines = {lineId});
  }

  void _toggleSelection(String lineId) {
    setState(() {
      final next = {...?_selectedLines};
      if (!next.add(lineId)) next.remove(lineId);
      _selectedLines = next.isEmpty ? null : next;
    });
  }

  void _deleteSelected() {
    final ids = _selectedLines;
    if (ids == null) return;
    final note = _store.activeNote;
    if (note == null) return;
    final title = note.lines.isNotEmpty ? note.lines.first : null;
    if (title != null && ids.contains(title.id)) {
      _store.setLineText(note.id, title.id, '');
      ids.remove(title.id);
    }
    _store.deleteLines(note.id, ids);
    setState(() => _selectedLines = null);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final theme = AppTheme.of(context);
    final colors = theme.colors;
    final t = store.strings;
    final tabs = _tabsFor(store);

    if (!store.isCards) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_pages.hasClients) return;
        final target = _indexFor(_store);
        if (target < 0 || target >= tabs.length) return;
        final current = _pages.page?.round();
        if (current != target) _pages.jumpToPage(target);
      });
    }

    final wide = _isWide;
    final drawer = _AppDrawer(
        docked: wide,
        onNewNote: () {
          _closeDrawer();
          store.createNote();
        },
        onSelectNote: (id) {
          _closeDrawer();
          _selectTab(id);
        },
        onOpenHistory: () {
          _closeDrawer();
          Navigator.of(context).push(appRoute(const HistoryScreen()));
        },
        onOpenDebts: () {
          _closeDrawer();
          Navigator.of(context).push(appRoute(const DebtsScreen()));
        },
        onOpenCalendar: () {
          _closeDrawer();
          Navigator.of(context).push(appRoute(const CalendarScreen()));
        },
        onOpenSummary: () {
          _closeDrawer();
          Navigator.of(context).push(appRoute(const SummaryScreen()));
        },
        onOpenReceiptScanner: () {
          _closeDrawer();
          Navigator.of(context).push(appRoute(const ReceiptScannerScreen()));
        },
        onOpenCommands: () {
          _closeDrawer();
          Navigator.of(context).push(appRoute(const CommandsScreen()));
        },
        onOpenBackup: () {
          _closeDrawer();
          Future.delayed(const Duration(milliseconds: 250), () {
            if (mounted && context.mounted) showBackupSheet(context);
          });
        },
        onOpenLegal: () {
          _closeDrawer();
          Future.delayed(const Duration(milliseconds: 250), () {
            if (mounted && context.mounted) showLegalSheet(context);
          });
        },
      );

    final scaffold = Scaffold(
      key: _scaffoldKey,
      onDrawerChanged: (isOpened) {
        if (isOpened) {
          FocusManager.instance.primaryFocus?.unfocus();
          SystemChannels.textInput.invokeMethod<void>('TextInput.hide').ignore();
        }
      },
      backgroundColor: theme.modern && !store.isCards ? colors.proBg : colors.bg,
      drawer: wide ? null : drawer,
      body: SafeArea(
        child: _withSidebar(wide && _sidebarOpen ? drawer : null, store.isCards
            ? CardsView(
                onMenu: _openDrawer,
                onSearch: () {
                  FocusManager.instance.primaryFocus?.unfocus();
                  Navigator.of(context).push(appRoute(const SearchScreen()));
                },
                onSettings: () {
                  FocusManager.instance.primaryFocus?.unfocus();
                  showSettingsSheet(context);
                },
              )
            : Column(
                children: [
                  if (_selectedLines != null)
                    _TopSelectionBar(
                      count: _selectedLines!.length,
                      onCancel: () => setState(() => _selectedLines = null),
                      onDelete: _deleteSelected,
                    )
                  else if (theme.modern)
                    AppTopBar(
                      onMenu: _openDrawer,
                      onSearch: () {
                        FocusManager.instance.primaryFocus?.unfocus();
                        Navigator.of(context).push(appRoute(const SearchScreen()));
                      },
                      onSettings: () {
                        FocusManager.instance.primaryFocus?.unfocus();
                        showSettingsSheet(context);
                      },
                      menuLabel: t.t('a11y.menu'),
                      searchLabel: t.t('a11y.search'),
                      settingsLabel: t.t('settings.title'),
                      modern: theme.modern,
                    ),
                  _NoteTabs(
                    onMenu: _openDrawer,
                    onSearch: () {
                      FocusManager.instance.primaryFocus?.unfocus();
                      Navigator.of(context).push(appRoute(const SearchScreen()));
                    },
                    onSettings: () {
                      FocusManager.instance.primaryFocus?.unfocus();
                      showSettingsSheet(context);
                    },
                    menuLabel: t.t('a11y.menu'),
                    searchLabel: t.t('a11y.search'),
                    settingsLabel: t.t('settings.title'),
                    notes: store.notes,
                    selectedTab: store.selectedTab,
                    modern: theme.modern,
                    showClipboard: !store.isModern,
                    onSelectClipboard: () => _selectTab('clipboard'),
                    onSelectNote: _selectTab,
                    onCloseNote: (id) {
                      setState(() => _selectedLines = null);
                      store.deleteNote(id);
                    },
                    onAddNote: () {
                      setState(() => _selectedLines = null);
                      store.createNote();
                    },
                    clipboardLabel: t.t('tab.clipboard'),
                    addLabel: t.t('a11y.addNote'),
                    closeLabel: t.t('a11y.closeNote'),
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: _pages,
                      onPageChanged: _onPageChanged,
                      itemCount: tabs.length,
                      itemBuilder: (context, index) {
                        if (!store.isModern && index == 0) return const ClipboardView();
                        final noteIndex = store.isModern ? index : index - 1;
                        if (noteIndex < 0 || noteIndex >= store.notes.length) {
                          return const SizedBox.shrink();
                        }
                        final note = store.notes[noteIndex];
                        return NoteEditor(
                          key: ValueKey('note-${note.id}'),
                          noteId: note.id,
                          selectedLineIds: _selectedLines,
                          selectionMode: _selectedLines != null,
                          onStartSelection: _startSelection,
                          onToggleSelect: _toggleSelection,
                          onOpenLink: (link, lineId) => showLinkDetailSheet(
                            context,
                            link: link,
                            fromNote: true,
                            lineId: lineId,
                          ),
                        );
                      },
                    ),
                  ),
                ],
              )),
      ),
    );
    return PopScope(
      canPop: _selectedLines == null,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _selectedLines != null) {
          setState(() => _selectedLines = null);
        }
      },
      child: scaffold,
    );
  }
}

class _TopSelectionBar extends StatelessWidget {
  final int count;
  final VoidCallback onCancel;
  final VoidCallback onDelete;
  const _TopSelectionBar({required this.count, required this.onCancel, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final t = store.strings;
    final colors = AppTheme.of(context).colors;
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: colors.divider))),
      child: Row(
        children: [
          IconButton(onPressed: onCancel, tooltip: t.t('a11y.cancelSelection'), icon: Icon(Icons.close, color: colors.text)),
          Expanded(
            child: Text(
              count == 1 ? t.t('selection.one') : t.t('selection.many', {'count': '$count'}),
              style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 15, color: colors.text),
            ),
          ),
          IconButton(onPressed: onDelete, tooltip: t.t('a11y.deleteSelected'), icon: Icon(Icons.delete_outline, color: colors.danger)),
        ],
      ),
    );
  }
}

class _NoteTabs extends StatefulWidget {
  final List<Note> notes;
  final String selectedTab;
  final bool modern;
  final bool showClipboard;
  final VoidCallback onSelectClipboard;
  final ValueChanged<String> onSelectNote;
  final ValueChanged<String> onCloseNote;
  final VoidCallback onAddNote;
  final String clipboardLabel;
  final String addLabel;
  final String closeLabel;
  final VoidCallback? onMenu;
  final VoidCallback? onSearch;
  final VoidCallback? onSettings;
  final String menuLabel;
  final String searchLabel;
  final String settingsLabel;
  const _NoteTabs({
    this.onMenu,
    this.onSearch,
    this.onSettings,
    this.menuLabel = '',
    this.searchLabel = '',
    this.settingsLabel = '',
    required this.notes,
    required this.selectedTab,
    required this.modern,
    this.showClipboard = true,
    required this.onSelectClipboard,
    required this.onSelectNote,
    required this.onCloseNote,
    required this.onAddNote,
    required this.clipboardLabel,
    required this.addLabel,
    required this.closeLabel,
  });

  @override
  State<_NoteTabs> createState() => _NoteTabsState();
}

class _NoteTabsState extends State<_NoteTabs> {
  final Map<String, GlobalKey> _keys = {};
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    // Open with the active note's tab fully visible.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final context = _keys[widget.selectedTab]?.currentContext;
      if (context != null) Scrollable.ensureVisible(context, alignment: 0.5);
    });
  }

  @override
  void didUpdateWidget(covariant _NoteTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedTab != widget.selectedTab) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final context = _keys[widget.selectedTab]?.currentContext;
        if (context != null) {
          Scrollable.ensureVisible(context, duration: const Duration(milliseconds: 220), alignment: 0.5);
        }
      });
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Classic look: one flat bar with the menu, the notes as file-like tabs,
  /// search and more options, separated by hairlines.
  Widget _buildFlat(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    final activeClipboard = widget.selectedTab == 'clipboard';
    final sep = BorderSide(color: colors.divider, width: 1);

    Widget action(IconData icon, VoidCallback? onTap, String label, {bool left = false}) => Semantics(
          button: true,
          label: label,
          child: InkWell(
            onTap: onTap,
            child: Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(border: left ? Border(left: sep) : Border(right: sep)),
              child: Icon(icon, size: 20, color: colors.textSecondary),
            ),
          ),
        );

    Widget tab({
      required Key key,
      required bool active,
      required VoidCallback onTap,
      IconData icon = Icons.description_outlined,
      String? label,
      VoidCallback? onClose,
    }) {
      return Container(
        key: key,
        decoration: BoxDecoration(
          color: active ? colors.bg : Colors.transparent,
          border: Border(right: sep),
        ),
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: 44,
            padding: EdgeInsets.only(left: label == null ? 14 : 12, right: onClose != null && active ? 4 : (label == null ? 14 : 13)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 16, color: active ? colors.accent : colors.textSecondary),
                if (label != null) ...[
                  const SizedBox(width: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 150),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'JetBrainsMono',
                        fontWeight: active ? FontWeight.w700 : FontWeight.w400,
                        fontSize: 13.5,
                        color: active ? colors.text : colors.textSecondary,
                      ),
                    ),
                  ),
                ],
                if (onClose != null && active)
                  Semantics(
                    button: true,
                    label: widget.closeLabel,
                    child: InkResponse(
                      onTap: onClose,
                      radius: 14,
                      child: SizedBox(
                        width: 26,
                        height: 44,
                        child: Icon(Icons.close, size: 13, color: colors.textSecondary),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      height: 45,
      decoration: BoxDecoration(color: colors.keyBar, border: Border(bottom: sep)),
      child: Row(
        children: [
          if (widget.onMenu != null) action(Icons.menu, widget.onMenu, widget.menuLabel),
          if (widget.showClipboard)
            tab(
              key: const ValueKey('tab.clipboard'),
              active: activeClipboard,
              onTap: widget.onSelectClipboard,
              icon: Icons.content_paste,
            ),
          Expanded(
            child: _WheelScroll(
              controller: _scroll,
              child: SingleChildScrollView(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ...widget.notes.map((note) {
                    final key = _keys.putIfAbsent(note.id, () => GlobalKey());
                    return tab(
                      key: key,
                      active: note.id == widget.selectedTab,
                      onTap: () => widget.onSelectNote(note.id),
                      label: note.name,
                      onClose: () => widget.onCloseNote(note.id),
                    );
                  }),
                  Semantics(
                    button: true,
                    label: widget.addLabel,
                    child: InkWell(
                      onTap: widget.onAddNote,
                      child: SizedBox(
                        width: 42,
                        height: 44,
                        child: Icon(Icons.add, size: 18, color: colors.textSecondary),
                      ),
                    ),
                  ),
                ],
              ),
            )),
          ),
          if (widget.onSearch != null) action(Icons.search, widget.onSearch, widget.searchLabel, left: true),
          if (widget.onSettings != null) action(Icons.more_horiz, widget.onSettings, widget.settingsLabel, left: true),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.modern) return _buildFlat(context);
    final colors = AppTheme.of(context).colors;
    final activeClipboard = widget.selectedTab == 'clipboard';
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: widget.modern ? colors.proBg : colors.bg,
        border: widget.modern ? null : Border(bottom: BorderSide(color: colors.divider)),
      ),
      child: Row(
        children: [
          if (widget.showClipboard)
            InkWell(
            key: const ValueKey('tab.clipboard'),
            onTap: widget.onSelectClipboard,
            child: Container(
              width: 48,
              height: 44,
              decoration: BoxDecoration(
                color: widget.modern
                    ? (activeClipboard ? colors.accentSoft : Colors.transparent)
                    : colors.surface,
                borderRadius: widget.modern ? BorderRadius.circular(12) : null,
                border: widget.modern
                    ? null
                    : Border(right: BorderSide(color: colors.divider)),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(
                    Icons.content_paste,
                    size: 18,
                    color: activeClipboard ? colors.text : colors.textSecondary,
                  ),
                  if (!widget.modern && activeClipboard)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(height: 2, color: colors.accent),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: _WheelScroll(
              controller: _scroll,
              child: SingleChildScrollView(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ...widget.notes.map((note) {
                    final key = _keys.putIfAbsent(note.id, () => GlobalKey());
                    final active = note.id == widget.selectedTab;
                    return Container(
                      key: key,
                      margin: widget.modern ? const EdgeInsets.symmetric(vertical: 6, horizontal: 2) : EdgeInsets.zero,
                      decoration: BoxDecoration(
                        color: widget.modern && active ? colors.accentSoft : Colors.transparent,
                        borderRadius: widget.modern ? BorderRadius.circular(999) : null,
                        border: !widget.modern && active
                            ? Border(bottom: BorderSide(color: colors.accent, width: 2))
                            : null,
                      ),
                      child: Row(
                        children: [
                          InkWell(
                            onTap: () => widget.onSelectNote(note.id),
                            child: Container(
                              height: widget.modern ? 32 : 44,
                              padding: EdgeInsets.only(left: widget.modern ? 10 : 16, right: widget.modern ? 2 : 2),
                              alignment: Alignment.center,
                              child: Text(
                                note.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Manrope',
                                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                                  fontSize: 14,
                                  color: active ? colors.text : colors.textSecondary,
                                ),
                              ),
                            ),
                          ),
                          InkResponse(
                            onTap: () => widget.onCloseNote(note.id),
                            radius: 14,
                            child: SizedBox(
                              width: widget.modern ? 28 : 24,
                              height: widget.modern ? 32 : 44,
                              child: Icon(Icons.close, size: 12, color: colors.textSecondary),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  InkWell(
                    onTap: widget.onAddNote,
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: Icon(Icons.add, size: 20, color: colors.text),
                    ),
                  ),
                ],
              ),
            )),
          ),
        ],
      ),
    );
  }
}

/// Lets the mouse wheel move the row of tabs sideways.
class _WheelScroll extends StatelessWidget {
  final ScrollController controller;
  final Widget child;
  const _WheelScroll({required this.controller, required this.child});

  @override
  Widget build(BuildContext context) => Listener(
        onPointerSignal: (event) {
          if (event is! PointerScrollEvent || !controller.hasClients) return;
          if (event.scrollDelta.dy == 0 || HardwareKeyboard.instance.isShiftPressed) return;
          final position = controller.position;
          controller.jumpTo(
            (position.pixels + event.scrollDelta.dy).clamp(position.minScrollExtent, position.maxScrollExtent),
          );
        },
        child: child,
      );
}

class _AppDrawer extends StatefulWidget {
  final bool docked;
  final VoidCallback onNewNote;
  final ValueChanged<String> onSelectNote;
  final VoidCallback onOpenHistory;
  final VoidCallback onOpenDebts;
  final VoidCallback onOpenCalendar;
  final VoidCallback onOpenReceiptScanner;
  final VoidCallback onOpenSummary;
  final VoidCallback onOpenCommands;
  final VoidCallback onOpenBackup;
  final VoidCallback onOpenLegal;
  const _AppDrawer({
    this.docked = false,
    required this.onNewNote,
    required this.onSelectNote,
    required this.onOpenHistory,
    required this.onOpenDebts,
    required this.onOpenCalendar,
    required this.onOpenReceiptScanner,
    required this.onOpenSummary,
    required this.onOpenCommands,
    required this.onOpenBackup,
    required this.onOpenLegal,
  });

  @override
  State<_AppDrawer> createState() => _AppDrawerState();
}

class _AppDrawerState extends State<_AppDrawer> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final t = store.strings;
    final theme = AppTheme.of(context);
    final colors = theme.colors;
    final visibleNotes = _expanded ? store.notes : store.notes.take(4).toList();
    final width = MediaQuery.sizeOf(context).width * 0.84;
    final linksById = {for (final link in store.links) link.id: link};

    Widget section(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
          child: Text(
            text.toUpperCase(),
            style: TextStyle(
              fontFamily: 'Manrope',
              fontWeight: FontWeight.w700,
              fontSize: 11.5,
              letterSpacing: 0.8,
              color: colors.textSecondary,
            ),
          ),
        );

    Widget noteRow(Note note) {
      final active = note.id == store.activeNoteId;
      final calc = computeNote(note, linksById);
      final spent = calc.spent;
      return InkWell(
        onTap: () => widget.onSelectNote(note.id),
        child: Container(
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          color: active ? colors.accent.withValues(alpha: theme.dark ? 0.16 : 0.1) : Colors.transparent,
          child: Row(
            children: [
              Icon(Icons.description_outlined, size: 16, color: active ? colors.accent : colors.textSecondary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  note.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'JetBrainsMono',
                    fontWeight: active ? FontWeight.w700 : FontWeight.w400,
                    fontSize: 14,
                    color: active ? colors.text : colors.textSecondary,
                  ),
                ),
              ),
              if (spent != null && spent != 0)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 130),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      formatCurrency(spent, calc.currency, store.showCents),
                      style: TextStyle(
                        fontFamily: 'JetBrainsMono',
                        fontSize: 12.5,
                        color: active ? colors.accent : colors.textSecondary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    Widget swatch(String id, String label, Color a, Color b) {
      final selected = store.colorTheme == id;
      return Semantics(
        button: true,
        selected: selected,
        label: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            store.setColorTheme(id);
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 40,
                padding: EdgeInsets.all(selected ? 3 : 0),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: selected ? colors.accent : colors.border, width: selected ? 2 : 1),
                ),
                child: ClipOval(
                  child: CustomPaint(painter: _SplitCirclePainter(a, b)),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  fontSize: 11,
                  color: selected ? colors.text : colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final languageToggle = Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(color: colors.keyBar, borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final language in ['es', 'en'])
            GestureDetector(
              onTap: () => store.setLanguage(language),
              child: Container(
                width: 38,
                height: 26,
                alignment: Alignment.center,
                decoration: store.language == language
                    ? BoxDecoration(
                        color: colors.bg,
                        borderRadius: BorderRadius.circular(6),
                        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 2, offset: const Offset(0, 1))],
                      )
                    : null,
                child: Text(
                  language.toUpperCase(),
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    color: store.language == language ? colors.text : colors.textSecondary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    final content = SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
            child: Row(
              children: [
                const AppMark(size: 30),
                const SizedBox(width: 10),
                Expanded(child: Text(
                  t.t('app.name'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w800, fontSize: 18, color: colors.text),
                  )),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 16),
              children: [
                section(t.t('drawer.notes')),
                ...visibleNotes.map(noteRow),
                if (store.notes.length > 4)
                  InkWell(
                    onTap: () => setState(() => _expanded = !_expanded),
                    child: Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 46),
                      alignment: Alignment.centerLeft,
                      child: Text(
                        _expanded ? t.t('drawer.seeLess') : t.t('drawer.seeMore'),
                        style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w600, fontSize: 13, color: colors.textSecondary),
                      ),
                    ),
                  ),
                InkWell(
                  onTap: widget.onNewNote,
                  child: Container(
                    height: 42,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        Icon(Icons.add, size: 17, color: colors.accent),
                        const SizedBox(width: 10),
                        Expanded(child: Text(
                          t.t('tab.newNote'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontFamily: 'JetBrainsMono', fontWeight: FontWeight.w700, fontSize: 14, color: colors.accent),
                          )),
                      ],
                    ),
                  ),
                ),
                section(t.t('drawer.finance')),
                _DrawerRow(icon: Icons.pie_chart_outline, label: t.t('money.summary'), onTap: widget.onOpenSummary, first: true),
                _DrawerRow(icon: Icons.document_scanner_outlined, label: t.t('receipt.title'), onTap: widget.onOpenReceiptScanner),
                _DrawerRow(icon: Icons.payments_outlined, label: t.t('debts.title'), onTap: widget.onOpenDebts),
                _DrawerRow(icon: Icons.calendar_month_outlined, label: t.t('calendar.title'), onTap: widget.onOpenCalendar),
                _DrawerRow(icon: Icons.history, label: t.t('history.title'), onTap: widget.onOpenHistory),
                section(t.t('drawer.theme')),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(child: swatch('auto', t.t('settings.proThemeAuto'), lightColors.bg, darkColors.bg)),
                      Expanded(child: swatch('lila', t.t('settings.themeLila'), lightColors.bg, lightColors.accent)),
                      Expanded(child: swatch('noche', t.t('settings.themeNoche'), darkColors.bg, darkColors.accent)),
                      Expanded(child: swatch('ambar', t.t('settings.themeAmbar'), amberColors.bg, amberColors.accent)),
                      Expanded(child: swatch('classic', t.t('settings.themeClassic'), classicColors.bg, classicColors.accent)),
                    ],
                  ),
                ),
                section(t.t('drawer.preferences')),
                if (!store.isModern)
                  _DrawerRow(
                    icon: Icons.link,
                    label: t.t('clipboard.save'),
                    first: true,
                    onTap: () => store.setSaveLinksEnabled(!store.saveLinksEnabled),
                    trailing: Switch.adaptive(value: store.saveLinksEnabled, onChanged: store.setSaveLinksEnabled),
                  ),
                _DrawerRow(
                  icon: Icons.translate,
                  label: t.t('more.language'),
                  first: store.isModern,
                  onTap: () => store.setLanguage(store.language == 'es' ? 'en' : 'es'),
                  trailing: languageToggle,
                ),
                _DrawerRow(icon: Icons.tag, label: t.t('commands.title'), onTap: widget.onOpenCommands),
                _DrawerRow(icon: Icons.download_outlined, label: t.t('backup.title'), onTap: widget.onOpenBackup),
                _DrawerRow(icon: Icons.info_outline, label: t.t('drawer.legal'), onTap: widget.onOpenLegal),
              ],
            ),
          ),
        ],
      ),
    );

    if (widget.docked) {
      return Container(
        width: 290,
        decoration: BoxDecoration(border: Border(right: BorderSide(color: colors.divider))),
        child: Material(color: colors.bg, child: content),
      );
    }
    return Drawer(
      width: width > 330 ? 330 : width,
      backgroundColor: colors.bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(20)),
      ),
      child: content,
    );
  }
}

/// A circle split diagonally in two colors: the theme's paper and its accent.
class _SplitCirclePainter extends CustomPainter {
  final Color a;
  final Color b;
  const _SplitCirclePainter(this.a, this.b);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = a);
    final path = Path()
      ..moveTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = b);
  }

  @override
  bool shouldRepaint(covariant _SplitCirclePainter old) => old.a != a || old.b != b;
}

class _DrawerRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Widget? trailing;
  final bool first;
  const _DrawerRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.trailing,
    this.first = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 46,
        margin: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          border: first ? null : Border(top: BorderSide(color: colors.divider, width: 1)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 19, color: colors.textSecondary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w500, fontSize: 15, color: colors.text),
              ),
            ),
            trailing ?? Icon(Icons.chevron_right, size: 18, color: colors.textSecondary.withValues(alpha: 0.6)),
          ],
        ),
      ),
    );
  }
}
