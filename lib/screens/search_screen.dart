import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/models.dart';
import '../core/store.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focus = FocusNode();
  bool _pinnedOnly = false;

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final t = store.strings;
    final colors = AppTheme.of(context).colors;
    final query = _controller.text.trim().toLowerCase();
    final results = <_Result>[];
    if (query.isNotEmpty || _pinnedOnly) {
      for (final note in store.notes) {
        final nameMatch = !_pinnedOnly && query.isNotEmpty && note.name.toLowerCase().contains(query);
        final lines = <_LineResult>[];
        for (var i = 0; i < note.lines.length; i++) {
          final line = note.lines[i];
          if (!line.isText) continue;
          if (_pinnedOnly && !line.pinned) continue;
          if (query.isNotEmpty && !line.text.toLowerCase().contains(query)) continue;
          lines.add(_LineResult(line.id, line.text, i + 1));
        }
        if (nameMatch || lines.isNotEmpty) {
          results.add(_Result(note, nameMatch, lines));
        }
      }
      results.sort((a, b) => (b.nameMatch ? 1 : 0).compareTo(a.nameMatch ? 1 : 0));
    }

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
                  const SizedBox(width: 6),
                  Icon(Icons.search, size: 20, color: colors.textSecondary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      focusNode: _focus,
                      autofocus: true,
                      onChanged: (_) => setState(() {}),
                      textInputAction: TextInputAction.search,
                      style: TextStyle(fontFamily: 'Manrope', fontSize: 16, color: colors.text),
                      decoration: InputDecoration(
                        hintText: t.t('search.placeholder'),
                        hintStyle: TextStyle(fontFamily: 'Manrope', color: colors.textSecondary),
                        border: InputBorder.none,
                        isDense: true,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => setState(() => _pinnedOnly = !_pinnedOnly),
                    tooltip: t.t('a11y.showPinnedOnly'),
                    icon: Icon(
                      Icons.push_pin_outlined,
                      size: 20,
                      color: _pinnedOnly ? colors.accent : colors.textSecondary,
                    ),
                    style: IconButton.styleFrom(
                      backgroundColor: _pinnedOnly ? colors.accentSoft : Colors.transparent,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    tooltip: t.t('a11y.closeSearch'),
                    icon: Icon(Icons.close, size: 22, color: colors.text),
                  ),
                ],
              ),
            ),
            Expanded(
              child: results.isEmpty
                  ? EmptyState(
                      icon: _pinnedOnly && query.isEmpty ? Icons.push_pin_outlined : Icons.search,
                      message: _pinnedOnly && query.isEmpty
                          ? '${t.t('search.noPinnedTitle')}\n${t.t('search.noPinnedBody')}'
                          : '${t.t('search.noResultsTitle')}\n${t.t('search.noResultsBody')}',
                    )
                  : ListView.builder(
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      itemCount: results.length,
                      itemBuilder: (context, index) {
                        final result = results[index];
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            InkWell(
                              onTap: () {
                                store.selectTab(result.note.id);
                                Navigator.pop(context);
                              },
                              child: Container(
                                height: 36,
                                alignment: Alignment.centerLeft,
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                color: colors.surface,
                                child: Text(
                                  result.note.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Manrope',
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: colors.text,
                                  ),
                                ),
                              ),
                            ),
                            ...result.lines.map((line) => InkWell(
                                  onTap: () {
                                    store.selectTab(result.note.id);
                                    Navigator.pop(context);
                                  },
                                  child: Container(
                                    constraints: const BoxConstraints(minHeight: 40),
                                    padding: const EdgeInsets.symmetric(horizontal: 16),
                                    decoration: BoxDecoration(
                                      border: Border(bottom: BorderSide(color: colors.divider)),
                                    ),
                                    child: Row(
                                      children: [
                                        SizedBox(
                                          width: 18,
                                          child: Text(
                                            '${line.number}',
                                            textAlign: TextAlign.right,
                                            style: TextStyle(
                                              fontFamily: 'JetBrainsMono',
                                              fontSize: 11,
                                              color: colors.textSecondary,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            line.text.isEmpty ? t.t('note.untitled') : line.text,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontFamily: 'Manrope',
                                              fontSize: 15,
                                              color: colors.text,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                )),
                          ],
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Result {
  final Note note;
  final bool nameMatch;
  final List<_LineResult> lines;
  const _Result(this.note, this.nameMatch, this.lines);
}

class _LineResult {
  final String id;
  final String text;
  final int number;
  const _LineResult(this.id, this.text, this.number);
}
