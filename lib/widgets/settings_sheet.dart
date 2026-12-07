import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/evaluator.dart';
import '../core/models.dart';
import '../core/note_calc.dart';
import '../core/store.dart';
import '../theme/app_theme.dart';
import 'common.dart';

const String termsUrl = 'https://telegra.ph/T%C3%A9rminos-de-Uso--Notelink-10-25';
const String privacyUrl = 'https://telegra.ph/Pol%C3%ADtica-de-Privacidad--Notelink-10-25';

Future<void> showSettingsSheet(BuildContext context) {
  return showAppSheet(
    context,
    const _SettingsSheet(key: ValueKey('settings-sheet')),
  );
}

class _SettingsSheet extends StatelessWidget {
  const _SettingsSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final t = store.strings;
    final colors = AppTheme.of(context).colors;
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.88),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            const SheetHandle(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      t.t('settings.title'),
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontWeight: FontWeight.w800,
                        fontSize: 20,
                        color: colors.text,
                      ),
                    ),
                  ),
                  IconButton44(
                    icon: Icons.close,
                    size: 20,
                    tooltip: t.t('common.close'),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
                shrinkWrap: true,
                children: [
                  _Section(
                    label: t.t('settings.note'),
                    children: [
                      _ActionRow(
                        icon: Icons.ios_share,
                        label: t.t('more.shareNote'),
                        onTap: () => _shareNote(context, store),
                      ),
                    ],
                  ),
                  _Section(
                    label: t.t('settings.general'),
                    children: [
                      _SwitchRow(
                        label: t.t('clipboard.save'),
                        value: store.saveLinksEnabled,
                        onChanged: store.setSaveLinksEnabled,
                      ),
                    ],
                  ),
                  _Section(
                    label: t.t('settings.appearance'),
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SectionLabel(t.t('settings.noteStyle')),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: _StyleCard(
                                    label: t.t('settings.classic'),
                                    icon: Icons.view_agenda_outlined,
                                    selected: store.appearance == 'classic',
                                    onTap: () => store.setAppearance('classic'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _StyleCard(
                                    label: t.t('settings.cards'),
                                    icon: Icons.grid_view_rounded,
                                    selected: store.appearance == 'cards',
                                    onTap: () => store.setAppearance('cards'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _StyleCard(
                                    label: t.t('settings.pro'),
                                    icon: Icons.auto_awesome_outlined,
                                    selected: store.appearance == 'pro',
                                    onTap: () => store.setAppearance('pro'),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(child: SectionLabel(t.t('settings.proTheme'))),
                                Flexible(
                                  child: Text(
                                    store.colorTheme == 'auto'
                                        ? t.t('settings.proThemeAuto')
                                        : t.t(getPalette(store.colorTheme)?.labelKey ?? 'settings.proThemeAuto'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                      fontFamily: 'Manrope',
                                      fontWeight: FontWeight.w700,
                                      fontSize: 11,
                                      color: colors.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                _ThemeSwatch(
                                  id: 'auto',
                                  label: t.t('settings.proThemeAuto'),
                                  selected: store.colorTheme == 'auto',
                                  background: store.darkMode ? darkColors.bg : lightColors.bg,
                                  card: store.darkMode ? darkColors.card : lightColors.card,
                                  accent: store.darkMode ? darkColors.accent : lightColors.accent,
                                ),
                                ...palettes.map((p) => _ThemeSwatch(
                                      id: p.id,
                                      label: t.t(p.labelKey),
                                      selected: store.colorTheme == p.id,
                                      background: p.bg,
                                      card: p.card,
                                      accent: p.number,
                                    )),
                              ],
                            ),
                          ],
                        ),
                      ),
                      _divider(colors),
                      _SwitchRow(
                        label: t.t('more.darkMode'),
                        value: store.colorTheme == 'auto' ? store.darkMode : (getPalette(store.colorTheme)?.dark ?? store.darkMode),
                        onChanged: (value) {
                          if (store.colorTheme != 'auto') store.setColorTheme('auto');
                          store.setDarkMode(value);
                        },
                      ),
                      _divider(colors),
                      _SwitchRow(
                        label: t.t('more.showCents'),
                        value: store.showCents,
                        onChanged: store.setShowCents,
                      ),
                      _divider(colors),
                      _LanguageRow(store: store),
                      _divider(colors),
                      _TextSizeRow(store: store),
                    ],
                  ),
                  _Section(
                    label: t.t('settings.about'),
                    children: [
                      _ActionRow(
                        icon: Icons.info_outline,
                        label: t.t('drawer.legal'),
                        onTap: () {
                          final rootContext = Navigator.of(context).context;
                          Navigator.pop(context);
                          Future.delayed(const Duration(milliseconds: 250), () {
                            if (rootContext.mounted) showLegalSheet(rootContext);
                          });
                        },
                      ),
                      _divider(colors),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                        child: Row(
                          children: [
                            Text(
                              'NoteLink · ${t.t('settings.free')}',
                              style: TextStyle(fontFamily: 'Manrope', fontSize: 13, color: colors.textSecondary),
                            ),
                            const Spacer(),
                            Text(
                              'v1.0.0',
                              style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 11, color: colors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _shareNote(BuildContext context, AppStore store) async {
    final note = store.activeNote;
    if (note == null) return;
    final linksById = {for (final link in store.links) link.id: link};
    final calc = computeNote(note, linksById);
    final buffer = StringBuffer();
    for (var i = 0; i < note.lines.length; i++) {
      final line = note.lines[i];
      if (line.kind == LineKind.link) {
        final link = store.linkById(line.linkId);
        if (link == null) continue;
        final price = link.price != null ? '  ${formatCurrency(link.price!, link.currency, store.showCents)}' : '';
        buffer.writeln('${link.title}$price');
      } else {
        if (line.text.trim().isEmpty) continue;
        final display = lineDisplay(calc, i, store.showCents);
        buffer.writeln('${line.text}${display.value != null ? '  ${display.value}' : ''}');
      }
    }
    final summary = StringBuffer();
    summary.write('${store.strings.t('summary.spent')}: ${formatCurrency(calc.spent ?? 0, calc.currency, store.showCents)}');
    if (calc.income != null) {
      summary.write(' · ${store.strings.t('summary.income')}: ${formatCurrency(calc.income!, calc.currency, store.showCents)}');
    }
    if (calc.balance != null) {
      summary.write(' · ${store.strings.t('summary.balance')}: ${formatCurrency(calc.balance!, calc.currency, store.showCents)}');
    }
    final text = '${note.name}\n\n${buffer.toString()}\n$summary\n\nNoteLink';
    await SharePlus.instance.share(ShareParams(text: text, subject: note.name));
  }

  Widget _divider(AppColors colors) => Container(height: 1, color: colors.divider, margin: const EdgeInsets.only(left: 14));
}

class _Section extends StatelessWidget {
  final String label;
  final List<Widget> children;
  const _Section({required this.label, required this.children});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: SectionLabel(label),
          ),
          Container(
            decoration: BoxDecoration(color: colors.surface, borderRadius: BorderRadius.circular(14)),
            clipBehavior: Clip.antiAlias,
            child: Column(children: children),
          ),
        ],
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _ActionRow({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 54),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Icon(icon, size: 19, color: colors.accent),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 15, color: colors.text),
                ),
              ),
              Icon(Icons.chevron_right, size: 19, color: colors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _SwitchRow({required this.label, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return InkWell(
      onTap: () => onChanged(!value),
      child: Container(
        constraints: const BoxConstraints(minHeight: 54),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 15, color: colors.text),
              ),
            ),
            Switch.adaptive(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}

class _LanguageRow extends StatelessWidget {
  final AppStore store;
  const _LanguageRow({required this.store});

  @override
  Widget build(BuildContext context) {
    final t = store.strings;
    final colors = AppTheme.of(context).colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              t.t('more.language'),
              style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 15, color: colors.text),
            ),
          ),
          for (final language in ['es', 'en'])
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: InkWell(
                onTap: () => store.setLanguage(language),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 40,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: store.language == language ? colors.accent : colors.card,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: store.language == language ? colors.accent : colors.border),
                  ),
                  child: Text(
                    language.toUpperCase(),
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      color: store.language == language ? colors.white : colors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TextSizeRow extends StatelessWidget {
  final AppStore store;
  const _TextSizeRow({required this.store});

  @override
  Widget build(BuildContext context) {
    final t = store.strings;
    final colors = AppTheme.of(context).colors;
    final canDecrease = store.fontScale > fontScaleMin + 0.001;
    final canIncrease = store.fontScale < fontScaleMax - 0.001;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              t.t('more.textSize'),
              style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 15, color: colors.text),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: t.t('a11y.decreaseText'),
            onPressed: canDecrease ? () => store.setFontScale(store.fontScale - fontScaleStep) : null,
            icon: Icon(Icons.remove, size: 18, color: canDecrease ? colors.text : colors.textSecondary),
            style: IconButton.styleFrom(
              backgroundColor: colors.card,
              side: BorderSide(color: colors.border),
              minimumSize: const Size(32, 32),
            ),
          ),
          SizedBox(
            width: 48,
            child: Text(
              '${(store.fontScale * 100).round()}%',
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 12, color: colors.text),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: t.t('a11y.increaseText'),
            onPressed: canIncrease ? () => store.setFontScale(store.fontScale + fontScaleStep) : null,
            icon: Icon(Icons.add, size: 18, color: canIncrease ? colors.text : colors.textSecondary),
            style: IconButton.styleFrom(
              backgroundColor: colors.card,
              side: BorderSide(color: colors.border),
              minimumSize: const Size(32, 32),
            ),
          ),
        ],
      ),
    );
  }
}

class _StyleCard extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  const _StyleCard({required this.label, required this.icon, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: selected ? colors.bg : colors.bg.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? colors.accent : colors.border, width: selected ? 1.5 : 1),
        ),
        child: Column(
          children: [
            Icon(icon, size: 22, color: selected ? colors.accent : colors.textSecondary),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontWeight: FontWeight.w700,
                fontSize: 12,
                color: selected ? colors.text : colors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThemeSwatch extends StatelessWidget {
  final String id;
  final String label;
  final bool selected;
  final Color background;
  final Color card;
  final Color accent;
  const _ThemeSwatch({
    required this.id,
    required this.label,
    required this.selected,
    required this.background,
    required this.card,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkResponse(
          onTap: () {
            HapticFeedback.selectionClick();
            context.read<AppStore>().setColorTheme(id);
          },
          radius: 28,
          child: SizedBox(
            width: 64,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 40,
                  height: 40,
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: background,
                          border: Border.all(
                            color: selected ? colors.accent : colors.border,
                            width: selected ? 2.5 : 1,
                          ),
                        ),
                      ),
                      Container(
                        width: 21,
                        height: 21,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: card,
                          border: Border.all(color: colors.border, width: 1),
                        ),
                      ),
                      Positioned(
                        right: 2,
                        bottom: 2,
                        child: Container(
                          width: 13,
                          height: 13,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: accent,
                            border: Border.all(color: colors.card, width: 1.5),
                          ),
                        ),
                      ),
                      if (selected)
                        Positioned(
                          top: -2,
                          right: -2,
                          child: Container(
                            width: 17,
                            height: 17,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: colors.accent,
                              border: Border.all(color: colors.card, width: 1.5),
                            ),
                            child: Icon(Icons.check, size: 10, color: colors.white),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  label,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 10,
                    height: 1.15,
                    color: selected ? colors.text : colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> showLegalSheet(BuildContext context) {
  final store = context.read<AppStore>();
  final t = store.strings;
  final colors = AppTheme.of(context).colors;
  return showAppSheet(
    context,
    SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.info_outline, size: 20, color: colors.accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    t.t('drawer.legal'),
                    style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w800, fontSize: 18, color: colors.text),
                  ),
                ),
                IconButton44(
                  icon: Icons.close,
                  size: 20,
                  tooltip: t.t('common.close'),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _LegalRow(label: t.t('drawer.terms'), url: termsUrl),
            const SizedBox(height: 8),
            _LegalRow(label: t.t('drawer.privacy'), url: privacyUrl),
          ],
        ),
      ),
    ),
  );
}

class _LegalRow extends StatelessWidget {
  final String label;
  final String url;
  const _LegalRow({required this.label, required this.url});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          final uri = Uri.tryParse(url);
          if (uri == null) return;
          try {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          } catch (_) {
            // No browser available.
          }
        },
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 15, color: colors.text),
                ),
              ),
              Icon(Icons.open_in_new, size: 18, color: colors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
