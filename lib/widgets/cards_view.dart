import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/evaluator.dart';
import '../core/models.dart';
import '../core/note_calc.dart';
import '../core/store.dart';
import '../theme/app_theme.dart';
import 'desktop_page.dart';
import '../widgets/common.dart';
import '../widgets/link_sheets.dart';
import '../widgets/note_editor.dart';

class CardsView extends StatefulWidget {
  final VoidCallback onMenu;
  final VoidCallback onSearch;
  final VoidCallback onSettings;
  const CardsView({super.key, required this.onMenu, required this.onSearch, required this.onSettings});

  @override
  State<CardsView> createState() => _CardsViewState();
}

class _CardsViewState extends State<CardsView> {
  String _listTab = 'notes';
  String? _openFolderId;
  Set<String>? _selectedIds;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final t = store.strings;
    final colors = AppTheme.of(context).colors;
    final linksById = {for (final link in store.links) link.id: link};
    final summaries = {for (final note in store.notes) note.id: computeNote(note, linksById)};
    final foldersById = {for (final folder in store.folders) folder.id: folder};
    final openFolder = _openFolderId != null ? foldersById[_openFolderId] : null;
    final visibleNotes = _openFolderId == null
        ? store.notes
        : store.notes.where((n) => n.folderId == _openFolderId).toList();

    final top = _selectedIds != null
        ? _SelectionBar(
            count: _selectedIds!.length,
            onCancel: () => setState(() => _selectedIds = null),
            onDelete: () {
              for (final id in _selectedIds!) {
                store.deleteNote(id);
              }
              setState(() => _selectedIds = null);
            },
          )
        : AppTopBar(
            onMenu: widget.onMenu,
            onSearch: widget.onSearch,
            onSettings: widget.onSettings,
            menuLabel: t.t('a11y.menu'),
            searchLabel: t.t('a11y.search'),
            settingsLabel: t.t('settings.title'),
          );

    return Stack(
      children: [
        Column(
          children: [
            top,
            if (_selectedIds == null) _viewTabs(store),
            if (_selectedIds == null && _listTab == 'folders' && openFolder != null)
              _folderHeader(store, openFolder),
            Expanded(
              child: _selectedIds != null
                  ? _notesGrid(store, visibleNotes, summaries, foldersById)
                  : _listTab == 'folders' && openFolder == null
                      ? _foldersList(store)
                      : visibleNotes.isEmpty
                          ? Center(
                              child: EmptyState(
                                icon: openFolder != null ? Icons.folder_outlined : Icons.description_outlined,
                                message: openFolder != null ? t.t('folders.empty') : t.t('history.empty'),
                                action: openFolder != null
                                    ? PrimaryButton(
                                        label: t.t('tab.newNote'),
                                        icon: Icons.add,
                                        onPressed: () => _createNote(store),
                                      )
                                    : null,
                              ),
                            )
                          : _notesGrid(store, visibleNotes, summaries, foldersById),
            ),
          ],
        ),
        if (_selectedIds == null && !(_listTab == 'folders' && openFolder == null))
          Positioned(
            right: 20,
            bottom: 24,
            child: FloatingActionButton(
              onPressed: () => _createNote(store),
              backgroundColor: colors.accent,
              foregroundColor: colors.white,
              tooltip: t.t('a11y.addNote'),
              child: const Icon(Icons.add, size: 28),
            ),
          ),
      ],
    );
  }

  Widget _viewTabs(AppStore store) {
    final t = store.strings;
    final colors = AppTheme.of(context).colors;
    Widget tab(String id, IconData icon, String label) {
      final active = _listTab == id;
      return Expanded(
        child: InkWell(
          onTap: () => setState(() {
            _listTab = id;
            _openFolderId = null;
          }),
          borderRadius: BorderRadius.circular(999),
          child: Container(
            height: 38,
            decoration: BoxDecoration(
              color: active ? colors.accentSoft : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 16, color: active ? colors.accent : colors.textSecondary),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: active ? colors.accent : colors.textSecondary,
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
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: colors.surface, borderRadius: BorderRadius.circular(999)),
      child: Row(
        children: [
          tab('notes', Icons.description_outlined, t.t('folders.notesTab')),
          const SizedBox(width: 3),
          tab('folders', Icons.folder_outlined, t.t('folders.foldersTab')),
        ],
      ),
    );
  }

  Widget _folderHeader(AppStore store, Folder folder) {
    final t = store.strings;
    final colors = AppTheme.of(context).colors;
    final count = store.notes.where((n) => n.folderId == folder.id).length;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        children: [
          IconButton(
            onPressed: () => setState(() => _openFolderId = null),
            icon: Icon(Icons.chevron_left, size: 24, color: colors.text),
            tooltip: t.t('folders.back'),
          ),
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: colors.accentSoft, borderRadius: BorderRadius.circular(12)),
            child: Icon(Icons.folder_outlined, size: 20, color: colors.accent),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  folder.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 17, color: colors.text),
                ),
                Text(
                  count == 1 ? t.t('folders.noteCountOne') : t.t('folders.noteCountMany', {'count': '$count'}),
                  style: TextStyle(fontFamily: 'Manrope', fontSize: 12, color: colors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _notesGrid(
    AppStore store,
    List<Note> notes,
    Map<String, NoteCalc> summaries,
    Map<String, Folder> foldersById,
  ) {
    final colors = AppTheme.of(context).colors;
    final t = store.strings;
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        mainAxisExtent: 205,
      ),
      itemCount: notes.length,
      itemBuilder: (context, index) {
        final note = notes[index];
        final summary = summaries[note.id];
        final spent = summary?.spent ?? summary?.balance;
        final valueColor = spent != null && spent < 0
            ? colors.danger
            : summary?.spent != null
                ? colors.totalDot
                : colors.accent;
        final selected = _selectedIds?.contains(note.id) ?? false;
        final folder = foldersById[note.folderId];
        var preview = '';
        for (var i = 1; i < note.lines.length; i++) {
          final line = note.lines[i];
          if (line.isText && line.text.trim().isNotEmpty) {
            preview = line.text.trim();
            break;
          }
          if (line.kind == LineKind.link) {
            final link = store.linkById(line.linkId);
            if (link != null) {
              preview = link.title;
              break;
            }
          }
        }
        final bodyCount = note.lines.length > 1 ? note.lines.length - 1 : 0;
        return InkWell(
          onTap: () {
            if (_selectedIds != null) {
              _toggleSelected(note.id);
            } else {
              _openEditor(note.id);
            }
          },
          onLongPress: () => _toggleSelected(note.id),
          onSecondaryTap: () => _toggleSelected(note.id),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: selected ? colors.accent : colors.border, width: selected ? 1.5 : 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (selected)
                  Align(
                    alignment: Alignment.topRight,
                    child: Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(color: colors.accent, shape: BoxShape.circle),
                      child: Icon(Icons.check, size: 12, color: colors.white),
                    ),
                  ),
                if (folder != null)
                  Row(
                    children: [
                      Icon(Icons.folder_outlined, size: 11, color: colors.accent),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          folder.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 10, color: colors.accent),
                        ),
                      ),
                    ],
                  ),
                Text(
                  note.name.isEmpty ? t.t('note.untitled') : note.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 15, color: colors.text),
                ),
                const SizedBox(height: 4),
                Expanded(
                  child: Text(
                    preview.isEmpty ? t.t('cards.emptyNote') : preview,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: 'Manrope', fontSize: 12.5, height: 1.35, color: colors.textSecondary),
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Text(
                        '$bodyCount ${bodyCount == 1 ? t.t('section.line') : t.t('section.lines')}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10, color: colors.textSecondary),
                      ),
                    ),
                    if (spent != null) ...[
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          formatCurrency(spent, summary?.currency, store.showCents),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 12, color: valueColor),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _foldersList(AppStore store) {
    final t = store.strings;
    final colors = AppTheme.of(context).colors;
    final counts = <String, int>{};
    for (final note in store.notes) {
      if (note.folderId != null) counts[note.folderId!] = (counts[note.folderId!] ?? 0) + 1;
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        InkWell(
          onTap: () async {
            final id = await showFolderSheet(context, pick: false);
            if (id is String && id != '__none__') {
              setState(() {
                _listTab = 'folders';
                _openFolderId = id;
              });
            }
          },
          borderRadius: BorderRadius.circular(14),
          child: Container(
            height: 58,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colors.accent, style: BorderStyle.solid),
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(color: colors.accentSoft, borderRadius: BorderRadius.circular(11)),
                  child: Icon(Icons.add, size: 19, color: colors.accent),
                ),
                const SizedBox(width: 12),
                Text(
                  t.t('folders.new'),
                  style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 15, color: colors.accent),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        ...store.folders.map((folder) {
          final count = counts[folder.id] ?? 0;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              onTap: () => setState(() => _openFolderId = folder.id),
              onLongPress: () async {
                final confirmed = await showDialog<bool>(
                  context: context,
                  useSafeArea: true,
                  builder: (context) => AlertDialog(
                    title: Text(t.t('folders.deleteTitle')),
                    content: Text(t.t('folders.deleteBody', {'name': folder.name})),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(context, false), child: Text(t.t('folders.cancel'))),
                      TextButton(onPressed: () => Navigator.pop(context, true), child: Text(t.t('folders.delete'))),
                    ],
                  ),
                );
                if (confirmed == true) store.deleteFolder(folder.id);
              },
              borderRadius: BorderRadius.circular(14),
              child: Container(
                constraints: const BoxConstraints(minHeight: 64),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: colors.card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colors.border),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(color: colors.accentSoft, borderRadius: BorderRadius.circular(12)),
                      child: Icon(Icons.folder_outlined, size: 22, color: colors.accent),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            folder.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 15, color: colors.text),
                          ),
                          Text(
                            count == 1 ? t.t('folders.noteCountOne') : t.t('folders.noteCountMany', {'count': '$count'}),
                            style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11, color: colors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, size: 18, color: colors.textSecondary),
                  ],
                ),
              ),
            ),
          );
        }),
        if (store.folders.isEmpty)
          EmptyState(icon: Icons.folder_outlined, message: '${t.t('folders.emptyList')}\n${t.t('folders.listHint')}'),
      ],
    );
  }

  void _toggleSelected(String noteId) {
    HapticFeedback.selectionClick();
    setState(() {
      final next = {...?_selectedIds};
      if (!next.add(noteId)) next.remove(noteId);
      _selectedIds = next.isEmpty ? null : next;
    });
  }

  Future<void> _createNote(AppStore store) async {
    store.createNote();
    final id = store.activeNoteId;
    if (_openFolderId != null) store.setNoteFolder(id, _openFolderId);
    store.ensureLineCount(id, 2);
    await _openEditor(id);
    final note = store.noteById(id);
    if (note != null && !store.notes.any((n) => n.id != id)) {
      // There is always at least one note; leave it.
      return;
    }
    if (note != null &&
        note.lines.every((line) => line.isText && line.text.trim().isEmpty)) {
      store.deleteNote(id);
    }
  }

  Future<void> _openEditor(String noteId) async {
    final store = context.read<AppStore>();
    store.selectTab(noteId);
    await Navigator.of(context).push(
      appRoute(_CardEditorScreen(noteId: noteId)),
    );
  }
}

class _SelectionBar extends StatelessWidget {
  final int count;
  final VoidCallback onCancel;
  final VoidCallback onDelete;
  const _SelectionBar({required this.count, required this.onCancel, required this.onDelete});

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
              count == 1 ? t.t('cards.selectedOne') : t.t('cards.selectedMany', {'count': '$count'}),
              style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 15, color: colors.text),
            ),
          ),
          IconButton(onPressed: onDelete, tooltip: t.t('cards.deleteSelected'), icon: Icon(Icons.delete_outline, color: colors.danger)),
        ],
      ),
    );
  }
}

class _CardEditorScreen extends StatelessWidget {
  final String noteId;
  const _CardEditorScreen({required this.noteId});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final note = store.noteById(noteId);
    final t = store.strings;
    final colors = AppTheme.of(context).colors;
    if (note == null) return const SizedBox.shrink();
    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        child: Column(
          children: [
            Container(
              height: 56,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: colors.divider))),
              child: Row(
                children: [
                  IconButton(
                    tooltip: t.t('a11y.back'),
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.chevron_left, size: 24, color: colors.text),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      note.name.isEmpty ? t.t('note.untitled') : note.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 15, color: colors.text),
                    ),
                  ),
                  IconButton(
                    tooltip: t.t('folders.moveTo'),
                    onPressed: () async {
                      final id = await showFolderSheet(context, pick: true, selectedId: note.folderId);
                      if (id == '__none__') {
                        store.setNoteFolder(note.id, null);
                      } else if (id is String) {
                        store.setNoteFolder(note.id, id);
                      }
                    },
                    icon: Icon(
                      Icons.folder_outlined,
                      size: 20,
                      color: note.folderId != null ? colors.accent : colors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 4),
                  PrimaryButton(
                    label: t.t('cards.save'),
                    icon: Icons.check,
                    onPressed: () => Navigator.pop(context),
                  ),
                  const SizedBox(width: 4),
                ],
              ),
            ),
            Expanded(
              child: NoteEditor(
                noteId: note.id,
                selectedLineIds: null,
                selectionMode: false,
                onStartSelection: (_) {},
                onToggleSelect: (_) {},
                modernOverride: true,
                allowSelection: false,
                onOpenLink: (link, lineId) => showLinkDetailSheet(context, link: link, fromNote: true, lineId: lineId),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
