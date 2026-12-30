import 'dart:io' show Platform;

import '../core/currency.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/note_calc.dart';
import '../core/share_content.dart';
import '../core/platform.dart';
import '../core/store.dart';
import '../core/version.dart';
import '../services/home_widget.dart';
import '../services/notifications.dart';
import '../services/share_image.dart';
import '../theme/app_theme.dart';
import '../screens/onboarding_screen.dart';
import 'common.dart';
import 'desktop_page.dart';
import 'update_dialog.dart';

const String termsUrl = 'https://telegra.ph/T%C3%A9rminos-de-Uso--Notelink-10-25';
const String privacyUrl = 'https://drenepiedra.github.io/notelink-landing/docs/privacy-policy.html';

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
    final theme = AppTheme.of(context);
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
                  if (!theme.modern || NotificationService.supportsDaily || isDesktop)
                    _Section(
                      label: t.t('settings.general'),
                      children: [
                        if (NotificationService.supportsDaily) _DailyReminderRow(store: store),
                        if (Platform.isAndroid) ...[
                          _divider(colors),
                          _ActionRow(
                            icon: Icons.widgets_outlined,
                            label: t.t('widget.pin'),
                            onTap: () => _pinWidget(context, store),
                          ),
                        ],
                        if (Platform.isAndroid || isDesktop) ...[
                          if (NotificationService.supportsDaily) _divider(colors),
                          _SwitchRow(
                            label: t.t('money.voiceEngine'),
                            hint: t.t('money.voiceEngineHint'),
                            value: store.offlineVoice,
                            onChanged: store.setOfflineVoice,
                          ),
                        ],
                        if (!theme.modern) ...[
                          if (NotificationService.supportsDaily || isDesktop) _divider(colors),
                          _SwitchRow(
                            label: t.t('clipboard.save'),
                            value: store.saveLinksEnabled,
                            onChanged: store.setSaveLinksEnabled,
                          ),
                        ],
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
                          ],
                        ),
                      ),
                      _divider(colors),
                      _SwitchRow(
                        label: t.t('more.darkMode'),
                        value: theme.dark,
                        onChanged: store.setDarkMode,
                      ),
                      _divider(colors),
                      _SwitchRow(
                        label: t.t('more.showCents'),
                        value: store.showCents,
                        onChanged: store.setShowCents,
                      ),
                      _divider(colors),
                      _CurrencyRow(store: store),
                      _divider(colors),
                      _NumberFormatRow(store: store),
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
                        icon: Icons.waving_hand_outlined,
                        label: t.t('settings.replayOnboarding'),
                        onTap: () {
                          final navigator = Navigator.of(context);
                          navigator.pop();
                          navigator.push(appRoute<void>(const OnboardingScreen(replay: true)));
                        },
                      ),
                      if (isDesktop) ...[
                        _divider(colors),
                        _ActionRow(
                          icon: Icons.system_update_alt,
                          label: t.t('updates.check'),
                          onTap: () {
                            final rootContext = Navigator.of(context).context;
                            Navigator.pop(context);
                            checkForUpdates(rootContext, manual: true);
                          },
                        ),
                      ],
                      _divider(colors),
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
                              'v$appVersion',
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

  Future<void> _pinWidget(BuildContext context, AppStore store) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (await HomeWidgetService.requestPin()) return;
    navigator.pop();
    messenger.showSnackBar(SnackBar(content: Text(store.strings.t('widget.pinManual'))));
  }

  Future<void> _shareNote(BuildContext context, AppStore store) async {
    final note = store.activeNote;
    if (note == null) return;
    final t = store.strings;
    final linksById = {for (final link in store.links) link.id: link};
    final calc = computeNote(note, linksById);
    final lines = buildNoteShareLines(
      note: note,
      calc: calc,
      linksById: linksById,
      showCents: store.showCents,
    );
    final title = noteShareTitle(note, t.t('note.untitled'));
    try {
      await shareCardImage(
        context,
        appName: t.t('app.name'),
        title: title,
        lines: lines,
        single: false,
        subject: title,
      );
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(t.t('share.error')), duration: const Duration(seconds: 2)),
        );
      }
    }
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

class _DailyReminderRow extends StatelessWidget {
  final AppStore store;
  const _DailyReminderRow({required this.store});

  Future<void> _toggle(BuildContext context, bool enabled) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (enabled && !await NotificationService.hasPermission() && !await NotificationService.requestPermission()) {
      // The message would stay hidden behind the sheet.
      navigator.pop();
      messenger.showSnackBar(SnackBar(content: Text(store.strings.t('calendar.permissionDenied'))));
      return;
    }
    store.setDailyReminder(enabled);
  }

  Future<void> _pickTime(BuildContext context) async {
    final parts = store.dailyReminderTime.split(':').map(int.parse).toList();
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: parts[0], minute: parts[1]),
    );
    if (picked == null) return;
    String two(int v) => v.toString().padLeft(2, '0');
    store.setDailyReminder(store.dailyReminder, time: '${two(picked.hour)}:${two(picked.minute)}');
  }

  @override
  Widget build(BuildContext context) {
    final t = store.strings;
    final colors = AppTheme.of(context).colors;
    return InkWell(
      onTap: () => store.dailyReminder ? _pickTime(context) : _toggle(context, true),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.t('reminder.setting'),
                    style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 15, color: colors.text),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    store.dailyReminder
                        ? t.t('reminder.at', {'time': store.dailyReminderTime})
                        : t.t('reminder.help'),
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 12.5,
                      color: store.dailyReminder ? colors.accent : colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Switch.adaptive(value: store.dailyReminder, onChanged: (value) => _toggle(context, value)),
          ],
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  final String label;
  final String? hint;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _SwitchRow({required this.label, this.hint, required this.value, required this.onChanged});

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
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: hint == null ? 0 : 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 15, color: colors.text),
                    ),
                    if (hint != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        hint!,
                        style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w500, fontSize: 12.5, color: colors.textSecondary),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Switch.adaptive(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}

Future<void> showCurrencyPicker(BuildContext context, AppStore store) async {
  final t = store.strings;
  final picked = await showAppSheet<String>(
    context,
    Builder(builder: (context) {
      final colors = AppTheme.of(context).colors;
      final codes = ['auto', ...currencies.keys];
      return ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        children: [
          const Center(child: SheetHandle()),
          SheetHeader(title: t.t('money.currency'), onClose: () => Navigator.pop(context), closeLabel: t.t('a11y.close')),
          for (final code in codes)
            Material(
              type: MaterialType.transparency,
              child: ListTile(
                dense: true,
                leading: CurrencyFlag(code == 'auto' ? store.effectiveCurrencyAuto : code, width: 28),
                title: Text(
                  code == 'auto'
                      ? t.t('money.currencyAuto', {'code': store.effectiveCurrencyAuto})
                      : '$code  ${currencies[code]!.symbol}',
                  style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, color: colors.text),
                ),
                trailing: store.currency == code ? Icon(Icons.check, color: colors.accent) : null,
                onTap: () => Navigator.pop(context, code),
              ),
            ),
        ],
      );
    }),
  );
  if (picked != null) store.setCurrency(picked);
}

class _CurrencyRow extends StatelessWidget {
  final AppStore store;
  const _CurrencyRow({required this.store});

  @override
  Widget build(BuildContext context) {
    final t = store.strings;
    final colors = AppTheme.of(context).colors;
    final current = store.currency == 'auto'
        ? t.t('money.currencyAuto', {'code': store.effectiveCurrency})
        : store.currency;
    return InkWell(
      onTap: () => showCurrencyPicker(context, store),
      child: Container(
        constraints: const BoxConstraints(minHeight: 54),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          children: [
            Expanded(
              child: Text(
                t.t('money.currency'),
                style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 15, color: colors.text),
              ),
            ),
            const SizedBox(width: 8),
            CurrencyFlag(store.effectiveCurrency, width: 22),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.36),
              child: Text(
                current,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: 'Manrope', fontSize: 13, color: colors.textSecondary),
              ),
            ),
            Icon(Icons.chevron_right, size: 19, color: colors.textSecondary),
          ],
        ),
      ),
    );
  }
}

class _NumberFormatRow extends StatelessWidget {
  final AppStore store;
  const _NumberFormatRow({required this.store});

  @override
  Widget build(BuildContext context) {
    final t = store.strings;
    final colors = AppTheme.of(context).colors;
    final options = {
      'auto': t.t('money.numberAuto'),
      'comma': t.t('money.numberComma'),
      'dot': t.t('money.numberDot'),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t.t('money.numberFormat'),
            style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 15, color: colors.text),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final entry in options.entries)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: InkWell(
                      onTap: () => store.setNumberFormat(entry.key),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        height: 32,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: store.numberFormat == entry.key ? colors.accent : colors.card,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: store.numberFormat == entry.key ? colors.accent : colors.border),
                        ),
                        child: Text(
                          entry.value,
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                            color: store.numberFormat == entry.key ? colors.white : colors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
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
            const SizedBox(height: 8),
            _LegalRow(
              label: t.t('drawer.licenses'),
              onTap: () => showLicensePage(context: context, applicationName: 'NoteLink', applicationVersion: appVersion),
            ),
          ],
        ),
      ),
    ),
  );
}

class _LegalRow extends StatelessWidget {
  final String label;
  final String? url;

  /// Instead of opening [url].
  final VoidCallback? onTap;
  const _LegalRow({required this.label, this.url, this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap ?? () async {
          final uri = Uri.tryParse(url ?? '');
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
              Icon(onTap == null ? Icons.open_in_new : Icons.chevron_right, size: 18, color: colors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
