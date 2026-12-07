import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/evaluator.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/note_calc.dart';
import '../core/store.dart';
import '../core/time_utils.dart';
import '../screens/commands_screen.dart';
import '../theme/app_theme.dart';
import 'common.dart';

const double lineGutterWidth = 44;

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
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, FocusNode> _focusNodes = {};
  final Map<String, GlobalKey> _rowKeys = {};
  final ScrollController _scroll = ScrollController();
  String? _focusedLineId;
  String? _lastFocusedLineId;

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    for (final f in _focusNodes.values) {
      f.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  TextEditingController _controllerFor(NoteLine line) {
    final controller = _controllers.putIfAbsent(line.id, () => TextEditingController(text: line.text));
    if (controller.text != line.text) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || controller.text == line.text) return;
        final offset = controller.selection.isValid
            ? controller.selection.baseOffset.clamp(0, line.text.length)
            : line.text.length;
        controller.value = TextEditingValue(
          text: line.text,
          selection: TextSelection.collapsed(offset: offset),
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
          setState(() {
            _focusedLineId = line.id;
            _lastFocusedLineId = line.id;
          });
        } else if (_focusedLineId == line.id) {
          setState(() => _focusedLineId = null);
        }
      });
      node.onKeyEvent = (node, event) {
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
    final lineId = _focusedLineId ?? _lastFocusedLineId;
    if (lineId == null) return;
    final controller = _controllers[lineId];
    if (controller == null) return;
    final note = context.read<AppStore>().noteById(widget.noteId);
    NoteLine? line;
    for (final candidate in note?.lines ?? const <NoteLine>[]) {
      if (candidate.id == lineId) {
        line = candidate;
        break;
      }
    }
    if (line == null || !line.isText || line.pinned) return;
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
    final index = note.lines.indexWhere((l) => l.id == line.id);
    if (index < 0) return;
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

  void _showLineMenu(NoteLine line, int index, NoteCalc calc, Note note) {
    if (line.isText && line.text.trim().isEmpty) return;
    FocusScope.of(context).unfocus();
    final store = context.read<AppStore>();
    final t = store.strings;
    if (line.kind == LineKind.link) {
      final link = store.linkById(line.linkId);
      if (link == null) return;
      final value = link.price;
      showAppSheet(
        context,
        MenuSheet(
          title: link.title,
          subtitle: link.domain,
          closeLabel: t.t('sheet.close'),
          header: _LinePreview(
            number: index + 1,
            text: link.title,
            value: value != null ? formatCurrency(value, link.currency, store.showCents) : null,
          ),
          actions: [
            MenuAction(
              label: t.t('menu.share'),
              icon: Icons.ios_share,
              onTap: () => _shareLine(link.title, value, link.currency),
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
        ),
      );
      return;
    }

    final display = lineDisplay(calc, index, store.showCents);
    final value = calc.values[index];
    final pinned = line.pinned;
    showAppSheet(
      context,
      MenuSheet(
        title: line.text.trim().isEmpty ? t.t('note.untitled') : line.text,
        subtitle: t.t('a11y.editLine'),
        closeLabel: t.t('sheet.close'),
        header: _LinePreview(
          number: index + 1,
          text: line.text,
          value: display.value,
          total: calc.isTotal[index],
          income: calc.isIncome[index],
          negative: calc.isTotal[index] && value != null && value < 0,
        ),
        actions: [
          MenuAction(
            label: t.t('menu.share'),
            icon: Icons.ios_share,
            onTap: () => _shareLine(
              line.text,
              value,
              calc.currencies[index],
              total: calc.isTotal[index],
            ),
          ),
          if (index > 0)
            MenuAction(
              label: pinned ? t.t('menu.unpin') : t.t('menu.pin'),
              icon: Icons.push_pin_outlined,
              onTap: () => store.toggleLinePin(widget.noteId, line.id),
            ),
          if (value != null && !calc.isTotal[index])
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
      ),
    );
  }

  void _shareLine(String text, double? value, String? currency, {bool total = false}) {
    final store = context.read<AppStore>();
    final valueText = value != null ? formatCurrency(value, currency, store.showCents) : null;
    final body = valueText == null ? text : '$text\n$valueText';
    SharePlus.instance.share(ShareParams(text: '$body\n\nNoteLink'));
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
    final hidden = hiddenLineIds(note.lines);
    final lastLine = note.lines.isNotEmpty ? note.lines.last : null;
    final lastEmpty = lastLine != null && lastLine.isText && lastLine.text.isEmpty;
    final spare = (9 - note.lines.length).clamp(0, 1000);
    final trailing = lastEmpty ? spare : (spare < 1 ? 1 : spare);
    final modern = widget.modernOverride ?? theme.modern;

    final list = ListView.builder(
      controller: _scroll,
      padding: modern ? const EdgeInsets.symmetric(vertical: 4) : EdgeInsets.zero,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: note.lines.length + trailing,
      itemBuilder: (context, itemIndex) {
        if (itemIndex >= note.lines.length) {
          final number = note.lines.length + (itemIndex - note.lines.length) + 1;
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
        final resultColor = negativeTotal
            ? colors.danger
            : total || totalRef
                ? colors.text
                : calc.aggregateKind[itemIndex] == 'balance'
                    ? (theme.dark ? colors.white : colors.totalDot)
                    : income || calc.aggregateKind[itemIndex] == 'income'
                        ? colors.income
                        : display.kind != 'money'
                            ? colors.textSecondary
                            : colors.accent;

        return KeyedSubtree(
          key: _rowKey(line.id),
          child: Container(
            decoration: BoxDecoration(
              color: total && !modern
                  ? colors.totalTint
                  : selected
                      ? colors.accentSoft
                      : focused
                          ? colors.activeRow
                          : isCommentLine(line.text)
                              ? colors.surface
                              : Colors.transparent,
              border: modern
                  ? null
                  : Border(bottom: BorderSide(color: colors.divider, width: 1)),
            ),
            child: Column(
              children: [
                Stack(
                  children: [
                    if (!modern)
                      Positioned(
                        left: lineGutterWidth,
                        top: 0,
                        bottom: 0,
                        child: Container(width: 1, color: colors.divider),
                      ),
                    if (isCommentLine(line.text))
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
                      ),
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onTap: () {
                            if (widget.selectionMode) {
                              if (!line.pinned) widget.onToggleSelect(line.id);
                            }
                          },
                          child: Padding(
                            padding: const EdgeInsets.only(left: 12, right: 16),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                if (total && !modern)
                                  Container(
                                    width: 8,
                                    height: 8,
                                    margin: const EdgeInsets.only(right: 8),
                                    decoration: BoxDecoration(color: colors.totalDot, shape: BoxShape.circle),
                                  ),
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
                                  child: Stack(
                                    alignment: Alignment.centerLeft,
                                    children: [
                                      TextField(
                                        key: ValueKey('field-${line.id}'),
                                        controller: controller,
                                        focusNode: node,
                                        readOnly: line.pinned || widget.selectionMode,
                                        enableInteractiveSelection: !widget.selectionMode,
                                        maxLines: isCommentLine(line.text) ? null : 1,
                                        minLines: 1,
                                        textInputAction: isCommentLine(line.text)
                                            ? TextInputAction.newline
                                            : TextInputAction.next,
                                        onSubmitted: isCommentLine(line.text) ? null : (_) => _submit(line),
                                        onChanged: (text) {
                                          store.setLineText(widget.noteId, line.id, text);
                                        },
                                        style: TextStyle(
                                          fontFamily: 'Manrope',
                                          fontWeight: itemIndex == 0
                                              ? FontWeight.w800
                                              : total || totalRef || section
                                                  ? FontWeight.w700
                                                  : FontWeight.w500,
                                          fontSize: itemIndex == 0 ? (modern ? 27 : 20) : 16,
                                          height: itemIndex == 0 ? 1.22 : 1.3,
                                          fontStyle: isCommentLine(line.text) ? FontStyle.italic : FontStyle.normal,
                                          color: isCommentLine(line.text)
                                              ? colors.textSecondary
                                              : calc.aggregateKind[itemIndex] == 'balance'
                                                  ? colors.totalDot
                                                  : calc.aggregateKind[itemIndex] == 'income'
                                                      ? colors.income
                                                      : colors.text,
                                        ),
                                        cursorColor: colors.accent,
                                        cursorWidth: 1.6,
                                        decoration: InputDecoration(
                                          isDense: true,
                                          border: InputBorder.none,
                                          contentPadding: EdgeInsets.symmetric(
                                            vertical: itemIndex == 0 ? 8 : 10,
                                          ),
                                          hintText: itemIndex == 0 ? t.t('note.titlePlaceholder') : null,
                                          hintStyle: TextStyle(
                                            fontFamily: 'Manrope',
                                            fontWeight: FontWeight.w800,
                                            fontSize: 20,
                                            color: colors.textSecondary.withValues(alpha: 0.55),
                                          ),
                                        ),
                                      ),
                                      if (widget.selectionMode && !line.pinned)
                                        Positioned.fill(
                                          child: GestureDetector(
                                            behavior: HitTestBehavior.translucent,
                                            onTap: () => widget.onToggleSelect(line.id),
                                          ),
                                        )
                                      else if (!focused)
                                        Positioned.fill(
                                          child: GestureDetector(
                                            behavior: HitTestBehavior.translucent,
                                            onTap: () {
                                              if (line.pinned) {
                                                _showLineMenu(line, itemIndex, calc, note);
                                              } else {
                                                _focusLineLater(line.id);
                                              }
                                            },
                                            onLongPress: () => _showLineMenu(line, itemIndex, calc, note),
                                          ),
                                        ),
                                    ],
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
                                  Padding(
                                    padding: const EdgeInsets.only(left: 8),
                                    child: Text(
                                      display.value!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: total || totalRef ? 'JetBrainsMono' : 'JetBrainsMono',
                                        fontWeight: total || totalRef ? FontWeight.w700 : FontWeight.w500,
                                        fontSize: 15,
                                        color: resultColor,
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
                      ),
                    ],
                  ),
                    ],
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
                if (modern)
                  Container(
                    height: 0.7,
                    margin: const EdgeInsets.only(left: lineGutterWidth + 8, right: 16),
                    color: colors.divider,
                  ),
              ],
            ),
          ),
        );
      },
    );

    final summary = SummaryBar(calc: calc, showCents: store.showCents, modern: modern);
    final keys = QuickKeys(
      modern: modern,
      onInsert: _insertAtCursor,
      onHelp: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CommandsScreen())),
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

class _Gutter extends StatelessWidget {
  final int number;
  final bool pinned;
  final bool focused;
  final bool selected;
  final bool selectionMode;
  final bool modern;
  final VoidCallback? onToggleSelect;
  const _Gutter({
    required this.number,
    required this.pinned,
    required this.focused,
    required this.selected,
    required this.selectionMode,
    required this.modern,
    this.onToggleSelect,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return Container(
      width: lineGutterWidth,
      alignment: Alignment.center,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (pinned)
            Padding(
              padding: const EdgeInsets.only(right: 3),
              child: Icon(Icons.push_pin, size: 11, color: colors.accent),
            ),
          if (selectionMode && !pinned)
            InkResponse(
              onTap: onToggleSelect,
              radius: 12,
              child: Container(
                width: 17,
                height: 17,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? colors.accent : Colors.transparent,
                  border: Border.all(color: selected ? colors.accent : colors.border, width: 1.5),
                ),
                child: selected ? Icon(Icons.check, size: 11, color: colors.white) : null,
              ),
            )
          else
            Text(
              '$number',
              style: TextStyle(
                fontFamily: 'JetBrainsMono',
                fontWeight: focused ? FontWeight.w700 : FontWeight.w500,
                fontSize: 12,
                color: focused ? colors.text : colors.textSecondary,
              ),
            ),
        ],
      ),
    );
  }
}

class _TrailingRow extends StatelessWidget {
  final int number;
  final bool modern;
  final VoidCallback onTap;
  const _TrailingRow({required this.number, required this.modern, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 40),
        decoration: modern
            ? null
            : BoxDecoration(border: Border(bottom: BorderSide(color: colors.divider, width: 1))),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (!modern)
              Positioned(
                left: lineGutterWidth,
                top: 0,
                bottom: 0,
                child: Container(width: 1, color: colors.divider),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: lineGutterWidth,
                  child: Center(
                    child: Text(
                      '$number',
                      style: TextStyle(
                        fontFamily: 'JetBrainsMono',
                        fontSize: 12,
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                ),
                if (modern)
                  Expanded(
                    child: Center(
                      child: Container(
                        height: 0.7,
                        margin: const EdgeInsets.only(left: 12, right: 16),
                        color: colors.divider,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class LinkLineRow extends StatelessWidget {
  final int number;
  final SavedLink link;
  final bool selected;
  final bool selectionMode;
  final bool modern;
  final bool showCents;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  const LinkLineRow({
    super.key,
    required this.number,
    required this.link,
    required this.selected,
    required this.selectionMode,
    required this.modern,
    required this.showCents,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        decoration: BoxDecoration(
          color: selected ? colors.accentSoft : Colors.transparent,
          border: modern ? null : Border(bottom: BorderSide(color: colors.divider, width: 1)),
        ),
        constraints: const BoxConstraints(minHeight: 64),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (!modern)
              Positioned(
                left: lineGutterWidth,
                top: 0,
                bottom: 0,
                child: Container(width: 1, color: colors.divider),
              ),
            if (modern)
              Positioned(
                left: lineGutterWidth + 8,
                right: 16,
                bottom: 0,
                child: Container(height: 0.7, color: colors.divider),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: lineGutterWidth,
                  child: Center(
                    child: selectionMode
                        ? Container(
                            width: 17,
                            height: 17,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: selected ? colors.accent : Colors.transparent,
                              border: Border.all(color: selected ? colors.accent : colors.border, width: 1.5),
                            ),
                            child: selected ? Icon(Icons.check, size: 11, color: colors.white) : null,
                          )
                        : Text(
                            '$number',
                            style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 12, color: colors.textSecondary),
                          ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 12, right: 16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                    LinkThumb(title: link.title, imageUrl: link.imageUrl, tint: link.tint, size: 40, radius: 8),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            link.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: colors.text,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            link.domain,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'JetBrainsMono',
                              fontSize: 11,
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (link.price != null)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Text(
                          formatCurrency(link.price!, link.currency, showCents),
                          style: TextStyle(
                            fontFamily: 'JetBrainsMono',
                            fontSize: 15,
                            color: colors.accent,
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
      ),
    );
  }
}

class _LinePreview extends StatelessWidget {
  final int number;
  final String text;
  final String? value;
  final bool total;
  final bool income;
  final bool negative;
  const _LinePreview({
    required this.number,
    required this.text,
    this.value,
    this.total = false,
    this.income = false,
    this.negative = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: lineGutterWidth,
            alignment: Alignment.center,
            child: Text(
              '$number',
              style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11, color: colors.textSecondary),
            ),
          ),
          const SizedBox(width: 12),
          if (total)
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(color: colors.totalDot, shape: BoxShape.circle),
            ),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontWeight: total ? FontWeight.w700 : FontWeight.w500,
                fontSize: 15,
                color: colors.text,
              ),
            ),
          ),
          if (value != null)
            Padding(
              padding: const EdgeInsets.only(right: 16, left: 8),
              child: Text(
                value!,
                style: TextStyle(
                  fontFamily: 'JetBrainsMono',
                  fontWeight: total ? FontWeight.w700 : FontWeight.w500,
                  fontSize: 14,
                  color: negative ? colors.danger : income ? colors.income : total ? colors.text : colors.accent,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _WhatIfCard extends StatelessWidget {
  final double? before;
  final double? after;
  final String? currency;
  final bool showCents;
  final AppStrings strings;
  final VoidCallback onAdd;
  final VoidCallback onDiscard;
  const _WhatIfCard({
    required this.before,
    required this.after,
    required this.currency,
    required this.showCents,
    required this.strings,
    required this.onAdd,
    required this.onDiscard,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    final showProjection = before != null && after != null;
    final fits = after == null || after! >= 0;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        border: Border.all(color: colors.accent, width: 1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  strings.t('whatif.ifYouBuy'),
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: colors.text,
                  ),
                ),
              ),
              if (showProjection)
                Text(
                  '${formatCurrency(before!, currency, showCents)} → ${formatCurrency(after!, currency, showCents)}',
                  style: TextStyle(
                    fontFamily: 'JetBrainsMono',
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: fits ? colors.text : colors.danger,
                  ),
                ),
            ],
          ),
          if (!showProjection) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(Icons.warning_amber_rounded, size: 16, color: colors.accent),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    strings.t('whatif.needsIncome'),
                    style: TextStyle(fontFamily: 'Manrope', fontSize: 12, height: 1.35, color: colors.textSecondary),
                  ),
                ),
              ],
            ),
          ],
          if (showProjection) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(fits ? Icons.check : Icons.close, size: 16, color: fits ? colors.income : colors.danger),
                const SizedBox(width: 6),
                Text(
                  fits ? strings.t('whatif.fits') : strings.t('whatif.short'),
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: fits ? colors.income : colors.danger,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: PrimaryButton(label: strings.t('whatif.add'), icon: Icons.add, onPressed: onAdd),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PrimaryButton(label: strings.t('whatif.discard'), secondary: true, onPressed: onDiscard),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class SummaryBar extends StatelessWidget {
  final NoteCalc calc;
  final bool showCents;
  final bool modern;
  const SummaryBar({super.key, required this.calc, required this.showCents, this.modern = false});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    final t = AppStrings.of(context.read<AppStore>().language);
    final negative = calc.balance != null && calc.balance! < 0;
    final spentNegative = calc.spent != null && calc.spent! < 0;
    final incomeNegative = calc.income != null && calc.income! < 0;
    final content = Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: EdgeInsets.symmetric(horizontal: modern ? 18 : 16, vertical: 6),
      decoration: modern
          ? BoxDecoration(
              color: colors.card,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            )
          : BoxDecoration(
              border: Border(top: BorderSide(color: colors.divider, width: 1)),
              color: colors.bg,
            ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  t.t('summary.spent'),
                  style: TextStyle(fontFamily: 'Manrope', fontSize: 11, color: colors.textSecondary),
                ),
                Text(
                  formatCurrency(calc.spent ?? 0, calc.currency, showCents),
                  style: TextStyle(
                    fontFamily: 'JetBrainsMono',
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: spentNegative ? colors.danger : colors.totalDot,
                  ),
                ),
              ],
            ),
          ),
          if (calc.income != null)
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    t.t('summary.income'),
                    style: TextStyle(fontFamily: 'Manrope', fontSize: 11, color: colors.textSecondary),
                  ),
                  Text(
                    formatCurrency(calc.income!, calc.currency, showCents),
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: incomeNegative ? colors.danger : colors.income,
                    ),
                  ),
                ],
              ),
            ),
          if (calc.balance != null)
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    t.t('summary.balance'),
                    style: TextStyle(fontFamily: 'Manrope', fontSize: 11, color: colors.textSecondary),
                  ),
                  Text(
                    formatCurrency(calc.balance!, calc.currency, showCents),
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: negative ? colors.danger : colors.accent,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
    return modern ? Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 8), child: content) : content;
  }
}

class QuickKeys extends StatelessWidget {
  final ValueChanged<String> onInsert;
  final VoidCallback? onHelp;
  final bool modern;
  const QuickKeys({super.key, required this.onInsert, this.onHelp, this.modern = false});

  static const keys = ['+', '−', '×', '÷', '/', '%', '(', ')', '?'];

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    final t = AppStrings.of(context.read<AppStore>().language);
    return Container(
      height: modern ? 58 : 48,
      padding: modern ? const EdgeInsets.symmetric(horizontal: 8, vertical: 6) : EdgeInsets.zero,
      color: modern ? colors.proBg : colors.keyBar,
      child: Row(
        children: [
          for (final key in keys)
            Expanded(
              child: InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  onInsert(key);
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  margin: modern ? const EdgeInsets.symmetric(horizontal: 2) : EdgeInsets.zero,
                  alignment: Alignment.center,
                  decoration: modern
                      ? BoxDecoration(color: colors.card, borderRadius: BorderRadius.circular(12))
                      : null,
                  child: Text(
                    key,
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontWeight: FontWeight.w500,
                      fontSize: ['%', '(', ')', '/', '?'].contains(key) ? 17 : 20,
                      color: colors.text,
                    ),
                  ),
                ),
              ),
            ),
          if (onHelp != null)
            SizedBox(
              width: 38,
              child: InkWell(
                onTap: onHelp,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  margin: modern ? const EdgeInsets.only(left: 3) : EdgeInsets.zero,
                  alignment: Alignment.center,
                  decoration: modern
                      ? BoxDecoration(color: colors.card, borderRadius: BorderRadius.circular(12))
                      : null,
                  child: Tooltip(
                    message: t.t('commands.title'),
                    child: Icon(Icons.info_outline, size: 18, color: colors.textSecondary),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
