import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/evaluator.dart';
import '../core/models.dart';
import '../core/note_calc.dart';
import '../core/store.dart';
import '../core/time_utils.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Every note on one timeline, oldest first, by the day it was created.
/// Deleted notes keep their place, so they can be restored from there.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    // The newest notes are at the end: a long history opens there.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _deleteForever(Note note) async {
    final store = context.read<AppStore>();
    final t = store.strings;
    final danger = AppTheme.of(context).colors.danger;
    final confirmed = await showDialog<bool>(
      context: context,
      useSafeArea: true,
      builder: (context) => AlertDialog(
        title: Text(t.t('history.confirmTitle')),
        content: Text('“${note.name}”\n${t.t('history.confirmBody')}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(t.t('sheet.cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(t.t('history.deleteForever'), style: TextStyle(color: danger)),
          ),
        ],
      ),
    );
    if (confirmed == true) store.deleteNoteForever(note.id);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final t = store.strings;
    final colors = AppTheme.of(context).colors;
    final linksById = {for (final link in store.links) link.id: link};
    final items = [
      for (final note in store.notes) (note: note, deleted: false),
      for (final item in store.trash) (note: item.note, deleted: true),
    ]..sort((a, b) => a.note.createdAt.compareTo(b.note.createdAt));

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back, size: 24, color: colors.text),
          tooltip: t.t('a11y.back'),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          t.t('history.title'),
          style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w800, fontSize: 18, color: colors.text),
        ),
        centerTitle: true,
        backgroundColor: colors.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      body: items.isEmpty
          ? EmptyState(icon: Icons.history, message: t.t('history.empty'))
          : SingleChildScrollView(
              controller: _scroll,
              padding: EdgeInsets.fromLTRB(16, 0, 14, 20 + MediaQuery.paddingOf(context).bottom),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (:note, :deleted) in items)
                    _TimelineEntry(
                      key: ValueKey(note.id),
                      note: note,
                      deleted: deleted,
                      total: _totalOf(note, linksById, store.showCents),
                      onOpen: deleted
                          ? null
                          : () {
                              store.selectTab(note.id);
                              Navigator.pop(context);
                            },
                      onDelete: () {
                        HapticFeedback.selectionClick();
                        deleted ? _deleteForever(note) : store.deleteNote(note.id);
                      },
                      onRestore: deleted
                          ? () {
                              HapticFeedback.selectionClick();
                              store.restoreNote(note.id);
                            }
                          : null,
                    ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: 14,
                      height: 14,
                      margin: const EdgeInsets.only(left: (_railWidth - 14) / 2),
                      decoration: BoxDecoration(color: colors.accent, borderRadius: BorderRadius.circular(4)),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  String? _totalOf(Note note, Map<String, SavedLink> linksById, bool showCents) {
    final calc = computeNote(note, linksById);
    final spent = calc.spent;
    return spent == null ? null : formatCurrency(spent, calc.currency, showCents);
  }
}

/// Width of the column that holds the line and its circles.
const double _railWidth = 18;

class _TimelineEntry extends StatelessWidget {
  final Note note;
  final bool deleted;
  final String? total;
  final VoidCallback? onOpen;
  final VoidCallback onDelete;
  final VoidCallback? onRestore;

  const _TimelineEntry({
    super.key,
    required this.note,
    required this.deleted,
    required this.total,
    required this.onOpen,
    required this.onDelete,
    required this.onRestore,
  });

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final t = store.strings;
    final theme = AppTheme.of(context);
    final colors = theme.colors;
    final count = note.lines.where((l) => l.kind == LineKind.link || l.text.trim().isNotEmpty).length;
    final radius = BorderRadius.circular(12);
    final restore = onRestore;

    return Stack(
      children: [
        Positioned(
          left: (_railWidth - 2) / 2,
          top: 0,
          bottom: 0,
          width: 2,
          child: ColoredBox(color: colors.border),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: _railWidth,
                    height: _railWidth,
                    decoration: BoxDecoration(
                      color: colors.bg,
                      shape: BoxShape.circle,
                      border: Border.all(color: deleted ? colors.textSecondary : colors.accent, width: 3),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        text: shortDateLabel(note.createdAt, store.language),
                        children: [
                          if (deleted)
                            TextSpan(
                              text: '  ${t.t('history.deleted')}',
                              style: const TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w500, fontSize: 12),
                            ),
                        ],
                      ),
                      style: TextStyle(
                        fontFamily: 'JetBrainsMono',
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              Row(
                children: [
                  const SizedBox(width: _railWidth + 14),
                  Expanded(
                    child: CustomPaint(
                      foregroundPainter: _CardBorder(color: colors.border, dashed: deleted),
                      child: Material(
                        color: deleted ? Colors.transparent : colors.card,
                        borderRadius: radius,
                        child: InkWell(
                          borderRadius: radius,
                          onTap: onOpen,
                          child: Padding(
                            padding: const EdgeInsets.all(13),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  note.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'JetBrainsMono',
                                    fontWeight: FontWeight.w700,
                                    fontSize: 16,
                                    color: deleted ? colors.textSecondary : colors.text,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 8,
                                  children: [
                                    Text(
                                      count == 1 ? t.t('history.line') : t.t('history.lines', {'count': '$count'}),
                                      style: TextStyle(
                                        fontFamily: 'JetBrainsMono',
                                        fontSize: 12,
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                    if (total case final total?)
                                      Text(
                                        total,
                                        style: TextStyle(
                                          fontFamily: 'JetBrainsMono',
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                          color: deleted ? colors.textSecondary : colors.accent,
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _ActionButton(
                    icon: Icons.delete_outline,
                    tooltip: t.t(deleted ? 'history.deleteForever' : 'history.delete'),
                    color: colors.danger,
                    background: colors.danger.withValues(alpha: theme.dark ? 0.2 : 0.12),
                    onPressed: onDelete,
                  ),
                  const SizedBox(width: 8),
                  if (restore != null)
                    _ActionButton(
                      icon: Icons.replay,
                      tooltip: t.t('history.restore'),
                      color: colors.accentSoftText,
                      background: colors.accentSoft,
                      onPressed: restore,
                    )
                  else
                    const SizedBox(width: _ActionButton.size),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  static const double size = 44;

  final IconData icon;
  final String tooltip;
  final Color color;
  final Color background;
  final VoidCallback onPressed;

  const _ActionButton({
    required this.icon,
    required this.tooltip,
    required this.color,
    required this.background,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tooltip,
        icon: Icon(icon, size: 21, color: color),
        style: IconButton.styleFrom(
          backgroundColor: background,
          fixedSize: const Size.square(size),
          minimumSize: const Size.square(size),
          padding: EdgeInsets.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        onPressed: onPressed,
      );
}

/// Border of a note's card: a full line, or dashes when it is deleted.
class _CardBorder extends CustomPainter {
  final Color color;
  final bool dashed;
  const _CardBorder({required this.color, required this.dashed});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final outline = RRect.fromRectAndRadius((Offset.zero & size).deflate(0.5), const Radius.circular(12));
    if (!dashed) {
      canvas.drawRRect(outline, paint);
      return;
    }
    for (final metric in (Path()..addRRect(outline)).computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 8) {
        canvas.drawPath(metric.extractPath(at, at + 4), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_CardBorder old) => old.color != color || old.dashed != dashed;
}
