import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/dictation_text.dart';
import '../core/evaluator.dart';
import '../core/goals.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/note_calc.dart';
import '../core/platform.dart';
import '../core/share_content.dart';
import '../core/store.dart';
import '../core/time_utils.dart';
import '../screens/commands_screen.dart';
import '../services/desktop_bridge.dart';
import '../services/offline_dictation.dart';
import '../services/share_image.dart';
import '../services/voice_input.dart';
import '../theme/app_theme.dart';
import 'common.dart';
import 'desktop_page.dart';
import 'dictation_sheet.dart';
import 'expense_sheets.dart';
import 'line_menu.dart';
import 'tip_card.dart';
import '../core/expense_summary.dart';

part 'note_editor_rows.dart';

class NoteEditor extends StatefulWidget {
  final String noteId;
  final Set<String>? selectedLineIds;
  final bool selectionMode;
  final ValueChanged<String> onStartSelection;
  final ValueChanged<String> onToggleSelect;
  final void Function(SavedLink link, String lineId)? onOpenLink;
  final bool? modernOverride;
  final bool allowSelection;

  const NoteEditor({
    super.key,
    required this.noteId,
    required this.selectedLineIds,
    required this.selectionMode,
    required this.onStartSelection,
    required this.onToggleSelect,
    this.onOpenLink,
    this.modernOverride,
    this.allowSelection = true,
  });

  @override
  State<NoteEditor> createState() => NoteEditorState();
}

class NoteEditorState extends State<NoteEditor> {
  static const double _maxLineWidth = 960;

  final Map<String, TextEditingController> _controllers = {};
  final Map<String, FocusNode> _focusNodes = {};
  final Map<String, GlobalKey> _rowKeys = {};
  final ScrollController _scroll = ScrollController();
  String? _focusedLineId;
  Timer? _longPressTimer;
  Offset? _longPressOrigin;
  String? _longPressLineId;

  @override
  void dispose() {
    _longPressTimer?.cancel();
    for (final c in _controllers.values) {
      c.dispose();
    }
    for (final f in _focusNodes.values) {
      f.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  /// Raw pointer tracking (not a gesture recognizer) so a plain tap still
  /// reaches the [TextField] and places the caret exactly where the user
  /// touched, while a held finger opens the line menu.
  void _beginLinePress(String lineId, Offset position) {
    if (widget.selectionMode) return;
    _longPressTimer?.cancel();
    _longPressOrigin = position;
    _longPressLineId = lineId;
    _longPressTimer = Timer(const Duration(milliseconds: 450), () {
      _longPressTimer = null;
      _longPressOrigin = null;
      final id = _longPressLineId;
      _longPressLineId = null;
      if (!mounted || id == null) return;
      final store = context.read<AppStore>();
      final note = store.noteById(widget.noteId);
      if (note == null) return;
      final index = note.lines.indexWhere((line) => line.id == id);
      if (index < 0) return;
      final line = note.lines[index];
      if (line.isText && line.text.trim().isEmpty) return;
      final linksById = {for (final link in store.links) link.id: link};
      _showLineMenu(line, index, computeNote(note, linksById), note);
    });
  }

  void _moveLinePress(Offset position) {
    final origin = _longPressOrigin;
    if (origin == null) return;
    if ((position - origin).distance > 12) _cancelLinePress();
  }

  void _cancelLinePress() {
    _longPressTimer?.cancel();
    _longPressTimer = null;
    _longPressOrigin = null;
    _longPressLineId = null;
  }

  TextEditingController _controllerFor(NoteLine line) {
    final controller = _controllers.putIfAbsent(line.id, () => TextEditingController(text: line.text));
    if (controller.text != line.text) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || controller.text == line.text) return;
        controller.value = TextEditingValue(
          text: line.text,
          selection: TextSelection.collapsed(offset: line.text.length),
        );
      });
    }
    return controller;
  }

  FocusNode _focusNodeFor(NoteLine line, AppStore store) {
    return _focusNodes.putIfAbsent(line.id, () {
      final node = FocusNode(debugLabel: 'line-${line.id}');
      node.addListener(() {
        if (!mounted) return;
        if (node.hasFocus) {
          setState(() => _focusedLineId = line.id);
        } else if (_focusedLineId == line.id) {
          setState(() => _focusedLineId = null);
        }
      });
      node.onKeyEvent = (node, event) {
        if (isDesktop && event is! KeyUpEvent) {
          final down = event.logicalKey == LogicalKeyboardKey.arrowDown;
          final up = event.logicalKey == LogicalKeyboardKey.arrowUp;
          if ((down || up) && !isCommentLine(line.text) && _plainKeyPress()) {
            return _moveToLine(line.id, down ? 1 : -1) ? KeyEventResult.handled : KeyEventResult.ignored;
          }
        }
        if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.backspace) {
          final controller = _controllers[line.id];
          if (controller != null && controller.text.isEmpty && line.isText && !line.pinned) {
            final note = store.noteById(widget.noteId);
            if (note != null) {
              final index = note.lines.indexWhere((l) => l.id == line.id);
              if (index > 0) {
                final prev = note.lines[index - 1];
                store.deleteLine(widget.noteId, line.id);
                _focusLineLater(prev.id);
                return KeyEventResult.handled;
              }
            }
          }
        }
        return KeyEventResult.ignored;
      };
      return node;
    });
  }

  bool _plainKeyPress() {
    final keyboard = HardwareKeyboard.instance;
    return !keyboard.isShiftPressed &&
        !keyboard.isControlPressed &&
        !keyboard.isMetaPressed &&
        !keyboard.isAltPressed;
  }

  /// Up/Down arrows on a physical keyboard go to the closest editable line,
  /// keeping the column like any text editor.
  bool _moveToLine(String fromId, int step) {
    final note = context.read<AppStore>().noteById(widget.noteId);
    if (note == null) return false;
    final hidden = hiddenLineIds(note.lines);
    final from = note.lines.indexWhere((l) => l.id == fromId);
    if (from < 0) return false;
    for (var i = from + step; i >= 0 && i < note.lines.length; i += step) {
      final target = note.lines[i];
      if (!target.isText || target.pinned || hidden.contains(target.id)) continue;
      final column = _controllers[fromId]?.selection.extentOffset ?? 0;
      _controllerFor(target).selection =
          TextSelection.collapsed(offset: column.clamp(0, target.text.length));
      final node = _focusNodes[target.id];
      if (node?.context != null) {
        node!.requestFocus();
      } else {
        _focusLineLater(target.id);
      }
      return true;
    }
    return false;
  }

  GlobalKey _rowKey(String lineId) => _rowKeys.putIfAbsent(lineId, () => GlobalKey());

  void _focusLineLater(String lineId, {int attempts = 6}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final node = _focusNodes[lineId];
      if (node != null) {
        node.requestFocus();
        final context = _rowKeys[lineId]?.currentContext;
        if (context != null) {
          Scrollable.ensureVisible(context, alignment: 0.45, duration: const Duration(milliseconds: 180));
        }
      } else if (attempts > 0) {
        Timer(const Duration(milliseconds: 30), () => _focusLineLater(lineId, attempts: attempts - 1));
      }
    });
  }

  void _insertAtCursor(String key) {
    final lineId = _focusedLineId;
    if (lineId == null) return;
    final controller = _controllers[lineId];
    if (controller == null) return;
    final selection = controller.selection;
    final text = controller.text;
    final start = selection.isValid ? selection.start.clamp(0, text.length) : text.length;
    final end = selection.isValid ? selection.end.clamp(0, text.length) : text.length;
    final next = text.replaceRange(start, end, key);
    controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: start + key.length),
    );
    context.read<AppStore>().setLineText(widget.noteId, lineId, next);
  }

  void _submit(NoteLine line) {
    final store = context.read<AppStore>();
    final note = store.noteById(widget.noteId);
    if (note == null) return;
    var index = note.lines.indexWhere((l) => l.id == line.id);
    if (index < 0) return;
    if (index > 0 && line.isText && !line.pinned) {
      final original = line.text;
      final parts = splitExpenseLine(original);
      if (parts != null) {
        final ids = store.splitLine(widget.noteId, line.id, parts);
        if (ids.length > 1) {
          _controllers[line.id]?.text = parts.first;
          _showSplitUndo(line.id, original, ids);
          index = note.lines.indexWhere((l) => l.id == ids.last);
          line = note.lines[index];
        }
      }
    }
    checkBudgetAlerts(context);
    if (index + 1 < note.lines.length) {
      final next = note.lines[index + 1];
      if (next.isText && next.text.isEmpty && !next.pinned) {
        _focusLineLater(next.id);
        return;
      }
    }
    final newId = store.insertLineAfter(widget.noteId, line.id);
    if (newId != null) _focusLineLater(newId);
  }

  void _showSplitUndo(String firstId, String original, List<String> ids) {
    final store = context.read<AppStore>();
    final t = store.strings;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(t.t('money.split', {'count': '${ids.length}'})),
        action: SnackBarAction(
          label: t.t('money.undo'),
          onPressed: () {
            store.deleteLines(widget.noteId, ids.skip(1));
            store.setLineText(widget.noteId, firstId, original);
            _controllers[firstId]?.text = original;
          },
        ),
      ),
    );
  }

  void _deleteLine(NoteLine line, int index) {
    final store = context.read<AppStore>();
    final note = store.noteById(widget.noteId);
    if (note == null) return;
    if (index == 0) {
      store.setLineText(widget.noteId, line.id, '');
      return;
    }
    String? prevId = index - 1 >= 0 ? note.lines[index - 1].id : null;
    store.deleteLine(widget.noteId, line.id);
    if (prevId != null) _focusLineLater(prevId);
  }

  void _ensureAndFocus(int number) {
    final store = context.read<AppStore>();
    final id = store.ensureLineCount(widget.noteId, number);
    if (id != null) _focusLineLater(id);
  }

  Rect? _lineRect(String lineId) {
    final object = _rowKeys[lineId]?.currentContext?.findRenderObject();
    if (object is! RenderBox || !object.hasSize) return null;
    return object.localToGlobal(Offset.zero) & object.size;
  }

  Color _resultColor({
    required AppColors colors,
    required bool dark,
    required bool total,
    required bool totalRef,
    required bool income,
    required String aggregateKind,
    required bool negative,
    required String displayKind,
  }) {
    if (negative) return colors.danger;
    if (total || totalRef) return colors.text;
    if (aggregateKind == 'balance') return dark ? colors.white : colors.totalDot;
    if (income || aggregateKind == 'income') return colors.income;
    if (displayKind != 'money') return colors.textSecondary;
    return colors.accent;
  }

  void _showLineMenu(NoteLine line, int index, NoteCalc calc, Note note) {
    if (line.isText && line.text.trim().isEmpty) return;
    HapticFeedback.mediumImpact();
    final anchor = _lineRect(line.id);
    FocusScope.of(context).unfocus();
    final store = context.read<AppStore>();
    final t = store.strings;
    final theme = AppTheme.of(context);
    final colors = theme.colors;
    if (line.kind == LineKind.link) {
      final link = store.linkById(line.linkId);
      if (link == null) return;
      final value = link.price;
      showLineActionMenu(
        context,
        anchor: anchor,
        dismissLabel: t.t('sheet.close'),
        preview: LineMenuPreview(
          number: index + 1,
          text: link.title,
          subtitle: link.domain,
          value: value != null ? formatCurrency(value, link.currency, store.showCents) : null,
          leading: LinkThumb(
            title: link.title,
            imageUrl: link.imageUrl,
            tint: link.tint,
            size: 34,
            radius: 8,
          ),
        ),
        actions: [
          MenuAction(
            label: t.t('menu.share'),
            icon: Icons.ios_share,
            onTap: () => _shareLineCard(
              ShareLineData(
                number: index + 1,
                text: link.title,
                value: value != null ? formatCurrency(value, link.currency, store.showCents) : null,
              ),
            ),
          ),
          MenuAction(
            label: t.t('menu.copyLine'),
            icon: Icons.copy,
            onTap: () {
              Clipboard.setData(ClipboardData(text: link.title));
              _toast(t.t('menu.copyLine'));
            },
          ),
          if (value != null)
            MenuAction(
              label: t.t('menu.copyResult'),
              icon: Icons.tag,
              onTap: () {
                Clipboard.setData(ClipboardData(text: formatCurrency(value, link.currency, store.showCents)));
                _toast(t.t('menu.copyResult'));
              },
            ),
          if (widget.allowSelection)
            MenuAction(
              label: t.t('menu.select'),
              icon: Icons.check,
              onTap: () {
                FocusScope.of(context).unfocus();
                widget.onStartSelection(line.id);
              },
            ),
          MenuAction(
            label: t.t('menu.delete'),
            icon: Icons.delete_outline,
            danger: true,
            onTap: () => _deleteLine(line, index),
          ),
        ],
      );
      return;
    }

    final display = lineDisplay(calc, index, store.showCents);
    final value = calc.values[index];
    final pinned = line.pinned;
    final total = calc.isTotal[index];
    final totalRef = !isTotalLine(line.text) && RegExp(r'\btotal\b', caseSensitive: false).hasMatch(line.text);
    final income = calc.isIncome[index];
    final aggregate = calc.aggregateKind[index] ?? '';
    final resultColor = _resultColor(
      colors: colors,
      dark: theme.dark,
      total: total,
      totalRef: totalRef,
      income: income,
      aggregateKind: aggregate,
      negative: total && value != null && value < 0,
      displayKind: display.kind,
    );
    showLineActionMenu(
      context,
      anchor: anchor,
      dismissLabel: t.t('sheet.close'),
      preview: LineMenuPreview(
        number: index + 1,
        text: line.text.trim().isEmpty ? t.t('note.untitled') : line.text,
        value: display.value,
        valueColor: resultColor,
        bold: total || totalRef,
        total: total,
        pinned: pinned,
        mutedText: isCommentLine(line.text),
      ),
      actions: [
        MenuAction(
          label: t.t('menu.share'),
          icon: Icons.ios_share,
          onTap: () => _shareLineCard(
            ShareLineData.fromCalc(
              number: index + 1,
              text: line.text,
              value: display.value,
              total: total,
              totalRef: totalRef,
              income: income,
              aggregate: aggregate,
              negative: total && value != null && value < 0,
              comment: isCommentLine(line.text),
              section: index > 0 && isSectionHeader(line.text),
            ),
          ),
        ),
        if (index > 0)
          MenuAction(
            label: pinned ? t.t('menu.unpin') : t.t('menu.pin'),
            icon: Icons.push_pin_outlined,
            onTap: () => store.toggleLinePin(widget.noteId, line.id),
          ),
        if (value != null && !total)
          MenuAction(
            label: t.t('menu.stats'),
            icon: Icons.bar_chart,
            onTap: () => _showStats(line, index, calc, note, value),
          ),
        MenuAction(
          label: t.t('menu.copyLine'),
          icon: Icons.copy,
          onTap: () {
            Clipboard.setData(ClipboardData(text: line.text));
            _toast(t.t('menu.copyLine'));
          },
        ),
        if (display.value != null)
          MenuAction(
            label: t.t('menu.copyResult'),
            icon: Icons.tag,
            onTap: () {
              Clipboard.setData(ClipboardData(text: display.value!));
              _toast(t.t('menu.copyResult'));
            },
          ),
        if (!pinned && index > 0)
          if (widget.allowSelection)
            MenuAction(
              label: t.t('menu.select'),
              icon: Icons.check,
              onTap: () {
                FocusScope.of(context).unfocus();
                widget.onStartSelection(line.id);
              },
            ),
        MenuAction(
          label: t.t('menu.delete'),
          icon: Icons.delete_outline,
          danger: true,
          onTap: () => _deleteLine(line, index),
        ),
      ],
    );
  }

  Future<void> _shareLineCard(ShareLineData data) async {
    final store = context.read<AppStore>();
    final t = store.strings;
    try {
      await shareCardImage(
        context,
        appName: t.t('app.name'),
        lines: [data],
        single: true,
        subject: data.text,
      );
    } catch (_) {
      if (mounted) _toast(t.t('share.error'));
    }
  }

  void _showStats(NoteLine line, int index, NoteCalc calc, Note note, double value) {
    final store = context.read<AppStore>();
    final t = store.strings;
    final gave = calc.isTotal[index]
        ? 'balance'
        : calc.isIncome[index]
            ? 'income'
            : 'expense';
    final title = line.text.trim();
    final share = sharePercentFor(gave, value, calc.spent, calc.income);
    final others = <({String label, double value})>[];
    for (var i = 1; i < note.lines.length; i++) {
      if (i == index) continue;
      final other = note.lines[i];
      double? otherValue;
      String label;
      if (other.kind == LineKind.link) {
        final link = store.linkById(other.linkId);
        otherValue = link?.price;
        label = link?.title ?? '';
      } else {
        otherValue = calc.values[i];
        label = other.text.trim();
      }
      if (otherValue != null && otherValue != 0) {
        others.add((label: label.isEmpty ? t.t('note.untitled') : label, value: otherValue));
      }
    }
    others.sort((a, b) => b.value.abs().compareTo(a.value.abs()));
    final bars = [
      (label: title.isEmpty ? t.t('note.untitled') : title, value: value, focus: true),
      ...others.take(8).map((o) => (label: o.label, value: o.value, focus: false)),
    ];
    var max = 1.0;
    for (final bar in bars) {
      if (bar.value.abs() > max) max = bar.value.abs();
    }
    showAppSheet(
      context,
      SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SheetHeader(
                title: t.t('stats.title'),
                subtitle: title,
                onClose: () => Navigator.pop(context),
                closeLabel: t.t('sheet.close'),
              ),
              const SizedBox(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Text(
                      formatCurrency(value, calc.currency, store.showCents),
                      style: TextStyle(
                        fontFamily: 'JetBrainsMono',
                        fontWeight: FontWeight.w700,
                        fontSize: 28,
                        color: AppTheme.of(context).colors.accent,
                      ),
                    ),
                  ),
                  if (share != null)
                    Text(
                      gave == 'income'
                          ? t.t('stats.ofIncome', {'percent': '${share.round()}'})
                          : gave == 'balance'
                              ? t.t('stats.balanceLine')
                              : t.t('stats.ofSpent', {'percent': '${share.round()}'}),
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                        color: AppTheme.of(context).colors.textSecondary,
                      ),
                    ),
                ],
              ),
              if (share != null) ...[
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: (share.clamp(0, 100)) / 100,
                    minHeight: 8,
                    backgroundColor: AppTheme.of(context).colors.surface,
                    valueColor: AlwaysStoppedAnimation(AppTheme.of(context).colors.accent),
                  ),
                ),
              ],
              const SizedBox(height: 22),
              SectionLabel(t.t('stats.composition')),
              const SizedBox(height: 10),
              if (others.isEmpty)
                Text(
                  t.t('stats.empty'),
                  style: TextStyle(fontFamily: 'Manrope', fontSize: 13, color: AppTheme.of(context).colors.textSecondary),
                )
              else
                ...bars.map((bar) {
                  final colors = AppTheme.of(context).colors;
                  final width = (bar.value.abs() / max).clamp(0.04, 1.0);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 92,
                          child: Text(
                            bar.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontWeight: bar.focus ? FontWeight.w700 : FontWeight.w500,
                              fontSize: 12,
                              color: bar.focus ? colors.text : colors.textBody,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Container(
                            height: 18,
                            alignment: Alignment.centerLeft,
                            decoration: BoxDecoration(
                              color: colors.surface,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: FractionallySizedBox(
                              widthFactor: width,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: bar.focus ? colors.accent : colors.border,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 86,
                          child: Text(
                            formatCurrency(bar.value, calc.currency, store.showCents),
                            textAlign: TextAlign.right,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'JetBrainsMono',
                              fontWeight: bar.focus ? FontWeight.w700 : FontWeight.w500,
                              fontSize: 11,
                              color: bar.focus ? colors.text : colors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
          ),
        ),
      ),
    );
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), duration: const Duration(seconds: 1)));
  }

  /// Empty line right after the last written one (before a trailing
  /// Total), created when needed.
  String? _newExpenseLineId() {
    final store = context.read<AppStore>();
    final note = store.noteById(widget.noteId);
    if (note == null) return null;
    final focused = _focusedLineId == null ? null : note.lines.where((l) => l.id == _focusedLineId).firstOrNull;
    if (focused != null && focused.isText && focused.text.trim().isEmpty && note.lines.indexOf(focused) > 0) {
      return focused.id;
    }
    var last = -1;
    for (var i = note.lines.length - 1; i >= 0; i--) {
      final l = note.lines[i];
      if (l.kind == LineKind.link || l.text.trim().isNotEmpty) {
        last = i;
        break;
      }
    }
    final lastLine = last >= 0 ? note.lines[last] : null;
    final endsWithTotal = lastLine != null && lastLine.isText && isTotalLine(lastLine.text) && last > 1;
    if (!endsWithTotal && last + 1 < note.lines.length && last + 1 > 0) {
      final next = note.lines[last + 1];
      if (next.isText && next.text.isEmpty && !next.pinned) return next.id;
    }
    return store.insertTextLine(widget.noteId, '');
  }

  void focusNewExpenseLine() {
    final id = _newExpenseLineId();
    if (id != null) _focusLineLater(id);
  }

  Future<void> dictateExpense() async {
    final store = context.read<AppStore>();
    final t = store.strings;
    String? text;
    String? uncorrected;
    if (store.offlineVoice && await OfflineDictation.isSupported()) {
      if (!mounted) return;
      final outcome = await showDictationSheet(context);
      if (!mounted || outcome == null) return;
      text = outcome.result?.text;
      uncorrected = outcome.result?.uncorrected;
    }
    // The system's dictation: the setting, or the button in the sheet.
    if (text == null) {
      if (isDesktop) {
        // It types straight into the focused line.
        focusNewExpenseLine();
        await Future<void>.delayed(const Duration(milliseconds: 250));
        final started = await DesktopBridge.startDictation();
        if (!started && mounted) _toast(t.t('money.voiceUnavailable'));
        return;
      }
      text = await _systemDictation();
    }
    if (!mounted || text == null) return;
    _insertDictated(text, uncorrected: uncorrected);
  }

  Future<String?> _systemDictation() async {
    final store = context.read<AppStore>();
    final t = store.strings;
    try {
      return await VoiceInput.listen(language: store.language, prompt: t.t('money.voiceListening'));
    } on VoiceUnavailable {
      if (mounted) _toast(t.t('money.voiceUnavailable'));
      return null;
    } catch (_) {
      return null;
    }
  }

  void _insertDictated(String text, {String? uncorrected}) {
    final store = context.read<AppStore>();
    final id = _newExpenseLineId();
    if (id == null) return;
    final note = store.noteById(widget.noteId);
    final line = note?.lines.where((l) => l.id == id).firstOrNull;
    if (line == null) return;
    _setLineTextImmediately(line, text);
    final parts = splitExpenseLine(text);
    if (parts != null) {
      final ids = store.splitLine(widget.noteId, id, parts);
      if (ids.length > 1) {
        _controllers[id]?.text = parts.first;
        uncorrected == null
            ? _showSplitUndo(id, text, ids)
            : _showDictationFix(id, text, uncorrected, added: ids.skip(1).toList());
      }
    } else if (uncorrected != null) {
      _showDictationFix(id, text, uncorrected);
    }
    checkBudgetAlerts(context);
  }

  /// The dictation added the zeros of a "mil": says so, with the way back.
  void _showDictationFix(String lineId, String text, String uncorrected, {List<String> added = const []}) {
    final store = context.read<AppStore>();
    final t = store.strings;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        // It covers the microphone: leaves by itself, for the next expense.
        persist: false,
        duration: const Duration(seconds: 5),
        content: Text(t.t('money.voiceChecked', {'text': text})),
        action: SnackBarAction(
          label: t.t('money.voiceUndoAmount', {'amount': changedAmount(text, uncorrected)}),
          onPressed: () {
            if (added.isNotEmpty) store.deleteLines(widget.noteId, added);
            // The same expenses, one per line, with the amounts as heard.
            final parts = splitExpenseLine(uncorrected);
            final first = parts?.first ?? uncorrected;
            store.setLineText(widget.noteId, lineId, uncorrected);
            if (parts != null) store.splitLine(widget.noteId, lineId, parts);
            _controllers[lineId]?.text = first;
          },
        ),
      ),
    );
  }

  void _setLineTextImmediately(NoteLine line, String text) {
    final controller = _controllers[line.id];
    if (controller != null) {
      controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
    context.read<AppStore>().setLineText(widget.noteId, line.id, text);
  }

  void _discardWhatIf(NoteLine line) {
    final store = context.read<AppStore>();
    if (line.pinned) store.toggleLinePin(widget.noteId, line.id);
    _setLineTextImmediately(line, '');
  }

  void _addWhatIf(NoteLine line) {
    final store = context.read<AppStore>();
    if (line.pinned) store.toggleLinePin(widget.noteId, line.id);
    _setLineTextImmediately(line, stripWhatIfMarker(line.text));
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final note = store.noteById(widget.noteId);
    if (note == null) return const SizedBox.shrink();
    final theme = AppTheme.of(context);
    final colors = theme.colors;
    final t = store.strings;
    final linksById = {for (final link in store.links) link.id: link};
    final calc = computeNote(note, linksById);
    final progress = calc.goals.any((g) => g != null) ? SavingsProgress.of(store.notes) : null;
    final hidden = hiddenLineIds(note.lines);
    if (store.pendingQuickAdd != null && store.selectedTab == widget.noteId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final mode = context.read<AppStore>().takeQuickAdd();
        if (mode == 'voice') {
          dictateExpense();
        } else if (mode != null) {
          focusNewExpenseLine();
        }
      });
    }
    final lastLine = note.lines.isNotEmpty ? note.lines.last : null;
    final lastEmpty = lastLine != null && lastLine.isText && lastLine.text.isEmpty;
    final spare = (9 - note.lines.length).clamp(0, 1000);
    final trailing = lastEmpty ? spare : (spare < 1 ? 1 : spare);
    final modern = widget.modernOverride ?? theme.modern;

    // At most one tip, right below the last line: first how a note works and,
    // once it has a few lines, what else a line can do.
    final tip = widget.selectionMode || store.selectedTab != widget.noteId
        ? null
        : store.pendingTips.contains('firstNote')
            ? 'firstNote'
            : store.pendingTips.contains('commands') && note.lines.length >= 7
                ? 'commands'
                : null;
    final tipRows = tip == null ? 0 : 1;

    Widget buildList(double side) => ListView.builder(
      controller: _scroll,
      padding: EdgeInsets.symmetric(horizontal: side, vertical: modern ? 4 : 0),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: note.lines.length + tipRows + trailing,
      itemBuilder: (context, itemIndex) {
        if (tip != null && itemIndex == note.lines.length) {
          return TipCard(key: ValueKey('tip-$tip'), id: tip);
        }
        if (itemIndex >= note.lines.length) {
          final number = itemIndex - tipRows + 1;
          return _TrailingRow(
            number: number,
            modern: modern,
            onTap: () => _ensureAndFocus(number),
          );
        }
        final line = note.lines[itemIndex];
        if (hidden.contains(line.id)) return const SizedBox.shrink();
        if (line.kind == LineKind.link) {
          final link = store.linkById(line.linkId);
          if (link == null) return const SizedBox.shrink();
          final selected = widget.selectedLineIds?.contains(line.id) ?? false;
          return KeyedSubtree(
            key: _rowKey(line.id),
            child: LinkLineRow(
              number: itemIndex + 1,
              link: link,
              selected: selected,
              selectionMode: widget.selectionMode,
              modern: modern,
              showCents: store.showCents,
              onTap: () {
                if (widget.selectionMode) {
                  widget.onToggleSelect(line.id);
                } else {
                  widget.onOpenLink?.call(link, line.id);
                }
              },
              onLongPress: () => _showLineMenu(line, itemIndex, calc, note),
            ),
          );
        }

        final value = calc.values[itemIndex];
        final display = lineDisplay(calc, itemIndex, store.showCents);
        final total = calc.isTotal[itemIndex];
        final totalRef = !isTotalLine(line.text) && RegExp(r'\btotal\b', caseSensitive: false).hasMatch(line.text);
        final income = calc.isIncome[itemIndex];
        final whatIf = calc.isWhatIf[itemIndex];
        final section = itemIndex > 0 && isSectionHeader(line.text);
        final collapsed = section && line.collapsed;
        final sectionMembers = section ? sectionLineCount(note.lines, itemIndex) : 0;
        final selected = widget.selectedLineIds?.contains(line.id) ?? false;
        final focused = _focusedLineId == line.id;
        final controller = _controllerFor(line);
        final node = _focusNodeFor(line, store);

        double? whatIfAfter;
        if (whatIf && value != null && calc.balance != null) {
          whatIfAfter = ((calc.balance! - value) * 100).round() / 100;
        }

        final negativeTotal = total && value != null && value < 0;
        final aggregate = calc.aggregateKind[itemIndex] ?? '';
        final resultColor = _resultColor(
          colors: colors,
          dark: theme.dark,
          total: total,
          totalRef: totalRef,
          income: income,
          aggregateKind: aggregate,
          negative: negativeTotal,
          displayKind: display.kind,
        );
        final goal = calc.goals[itemIndex];
        final incomeAmount = display.kind == 'money' && (income || aggregate == 'income');
        final badge = incomeAmount
            ? incomeBadge(colors, theme.dark)
            : total && !modern
                ? colors.accent.withValues(alpha: theme.dark ? 0.16 : 0.11)
                : null;
        final comment = isCommentLine(line.text);
        final locked = line.pinned;
        final notUnderstood = lineNotUnderstood(calc, line, itemIndex);

        return KeyedSubtree(
          key: _rowKey(line.id),
          child: Container(
            decoration: BoxDecoration(
              color: selected
                      ? colors.accentSoft
                      : focused
                          ? colors.activeRow
                          : comment
                              ? colors.surface
                              : Colors.transparent,
            ),
            child: Column(
              children: [
                Stack(
                  children: [
                    if (comment)
                      Positioned(
                        left: 0,
                        top: 0,
                        bottom: 0,
                        child: Container(width: 3, color: colors.accentSoftText),
                      ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        _Gutter(
                          number: itemIndex + 1,
                          pinned: line.pinned,
                          focused: focused,
                          selected: selected,
                          selectionMode: widget.selectionMode,
                          modern: modern,
                          onToggleSelect: line.pinned ? null : () => widget.onToggleSelect(line.id),
                          onTap: widget.selectionMode
                              ? null
                              : () {
                                  if (line.pinned) {
                                    _showLineMenu(line, itemIndex, calc, note);
                                  } else {
                                    HapticFeedback.selectionClick();
                                    node.requestFocus();
                                  }
                                },
                          onLongPress:
                              widget.selectionMode ? null : () => _showLineMenu(line, itemIndex, calc, note),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(left: 12, right: 16),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                if (section)
                                  InkResponse(
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      store.toggleSectionCollapsed(widget.noteId, line.id);
                                    },
                                    radius: 18,
                                    child: SizedBox(
                                      width: 36,
                                      height: 36,
                                      child: Icon(
                                        collapsed ? Icons.chevron_right : Icons.expand_more,
                                        size: 19,
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                  ),
                                Expanded(
                                  child: Listener(
                                    behavior: HitTestBehavior.translucent,
                                    onPointerDown: (event) => _beginLinePress(line.id, event.position),
                                    onPointerMove: (event) => _moveLinePress(event.position),
                                    onPointerUp: (_) => _cancelLinePress(),
                                    onPointerCancel: (_) => _cancelLinePress(),
                                    child: Stack(
                                    alignment: Alignment.centerLeft,
                                    children: [
                                      TextField(
                                        key: ValueKey('field-${line.id}'),
                                        controller: controller,
                                        focusNode: node,
                                        // Moving between lines must never leave a whole
                                        // line selected, or the next key would erase it.
                                        selectAllOnFocus: isDesktop ? false : null,
                                        readOnly: locked || widget.selectionMode,
                                        canRequestFocus: !locked,
                                        showCursor: !locked,
                                        enableInteractiveSelection: !widget.selectionMode && !locked,
                                        maxLines: comment ? null : 1,
                                        minLines: 1,
                                        scrollPadding: const EdgeInsets.fromLTRB(20, 20, 20, 220),
                                        textInputAction:
                                            comment ? TextInputAction.newline : TextInputAction.next,
                                        onSubmitted: comment ? null : (_) => _submit(line),
                                        onChanged: (text) {
                                          store.setLineText(widget.noteId, line.id, text);
                                        },
                                        onTapOutside: (_) => FocusScope.of(context).unfocus(),
                                        style: TextStyle(
                                          fontFamily: modern ? 'Manrope' : 'JetBrainsMono',
                                          fontWeight: itemIndex == 0
                                              ? (modern ? FontWeight.w800 : FontWeight.w700)
                                              : total || totalRef || section
                                                  ? FontWeight.w700
                                                  : (modern ? FontWeight.w500 : FontWeight.w400),
                                          fontSize: itemIndex == 0 ? (modern ? 27 : 15.5) : (modern ? 16 : 14.5),
                                          height: itemIndex == 0 && modern ? 1.22 : 1.3,
                                          fontStyle: comment ? FontStyle.italic : FontStyle.normal,
                                          color: comment
                                              ? colors.textSecondary
                                              : aggregate == 'balance'
                                                  ? colors.totalDot
                                                  : aggregate == 'income'
                                                      ? colors.income
                                                      : colors.text,
                                        ),
                                        cursorColor: colors.accent,
                                        cursorWidth: 1.6,
                                        decoration: InputDecoration(
                                          isDense: true,
                                          border: InputBorder.none,
                                          contentPadding: EdgeInsets.symmetric(
                                            vertical: modern ? (itemIndex == 0 ? 8 : 10) : 9,
                                          ),
                                          hintText: itemIndex == 0 ? t.t('note.titlePlaceholder') : null,
                                          hintStyle: TextStyle(
                                            fontFamily: modern ? 'Manrope' : 'JetBrainsMono',
                                            fontWeight: modern ? FontWeight.w800 : FontWeight.w700,
                                            fontSize: modern ? 27 : 15.5,
                                            height: modern ? 1.22 : 1.3,
                                            color: colors.textSecondary.withValues(alpha: 0.55),
                                          ),
                                        ),
                                      ),
                                      if (widget.selectionMode || locked)
                                        Positioned.fill(
                                          child: GestureDetector(
                                            behavior: HitTestBehavior.opaque,
                                            onTap: () {
                                              if (widget.selectionMode) {
                                                if (!locked) widget.onToggleSelect(line.id);
                                                return;
                                              }
                                              _showLineMenu(line, itemIndex, calc, note);
                                            },
                                            onLongPress: () {
                                              if (widget.selectionMode) {
                                                if (!locked) widget.onToggleSelect(line.id);
                                                return;
                                              }
                                              _showLineMenu(line, itemIndex, calc, note);
                                            },
                                          ),
                                        ),
                                    ],
                                  ),
                                  ),
                                ),
                                if (itemIndex == 0 && line.text.trim().isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(left: 8),
                                    child: Text(
                                      dateLabel(note.createdAt, store.language),
                                      style: TextStyle(
                                        fontFamily: 'JetBrainsMono',
                                        fontSize: 11,
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                  ),
                                if (display.value != null)
                                  GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: widget.selectionMode || itemIndex == 0 || total || goal != null
                                        ? null
                                        : () => showLineInsightSheet(context, noteId: widget.noteId, lineId: line.id),
                                    child: Padding(
                                      padding: const EdgeInsets.only(left: 8),
                                      // Very long amounts shrink instead of pushing the text out.
                                      child: ConstrainedBox(
                                        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.55),
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Container(
                                            padding: badge != null
                                                ? const EdgeInsets.symmetric(horizontal: 7, vertical: 2)
                                                : EdgeInsets.zero,
                                            decoration: badge != null
                                                ? BoxDecoration(color: badge, borderRadius: BorderRadius.circular(6))
                                                : null,
                                            child: Text(
                                              display.value!,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontFamily: 'JetBrainsMono',
                                                fontWeight: total || totalRef || incomeAmount
                                                    ? FontWeight.w700
                                                    : (modern ? FontWeight.w500 : FontWeight.w400),
                                                fontSize: modern ? 15 : 14.5,
                                                color: incomeAmount
                                                    ? incomeBadgeText(colors, theme.dark)
                                                    : total && !modern && !negativeTotal
                                                        ? colors.accent
                                                        : resultColor,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  )
                                else if (notUnderstood && !focused)
                                  InkResponse(
                                    onTap: () => showLineInsightSheet(context, noteId: widget.noteId, lineId: line.id),
                                    radius: 18,
                                    child: Padding(
                                      padding: const EdgeInsets.only(left: 8),
                                      child: Tooltip(
                                        message: t.t('money.notUnderstood'),
                                        child: Icon(Icons.help_outline, size: 18, color: colors.danger.withValues(alpha: 0.75)),
                                      ),
                                    ),
                                  ),
                                if (section && collapsed && sectionMembers >= 0)
                                  Padding(
                                    padding: const EdgeInsets.only(left: 8),
                                    child: Text(
                                      '$sectionMembers ${sectionMembers == 1 ? t.t('section.line') : t.t('section.lines')}',
                                      style: TextStyle(
                                        fontFamily: 'JetBrainsMono',
                                        fontSize: 11,
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                if (goal != null && progress != null)
                  _GoalProgress(
                    goal: goal,
                    saved: progress.savedFor(goal),
                    showCents: store.showCents,
                    strings: t,
                  ),
                if (whatIf && value != null)
                  _WhatIfCard(
                    before: calc.balance,
                    after: whatIfAfter,
                    currency: calc.currency,
                    showCents: store.showCents,
                    strings: t,
                    onAdd: () => _addWhatIf(line),
                    onDiscard: () => _discardWhatIf(line),
                  ),
              ],
            ),
          ),
        );
      },
    );

    // In a very wide window the amounts would end up far from their text.
    final list = isDesktop
        ? LayoutBuilder(
            builder: (context, box) => buildList(((box.maxWidth - _maxLineWidth) / 2).clamp(0, double.infinity)),
          )
        : buildList(0);

    final summary = SummaryBar(calc: calc, showCents: store.showCents, modern: modern);
    final keys = QuickKeys(
      modern: modern,
      onInsert: _insertAtCursor,
      onVoice: widget.selectionMode ? null : dictateExpense,
      onHelp: () => Navigator.of(context).push(appRoute(const CommandsScreen())),
    );

    if (modern) {
      return Column(
        children: [
          Expanded(
            child: Container(
              margin: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(22),
              ),
              clipBehavior: Clip.antiAlias,
              child: list,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: summary,
          ),
          keys,
        ],
      );
    }

    return Column(
      children: [
        Expanded(child: list),
        summary,
        keys,
      ],
    );
  }
}
