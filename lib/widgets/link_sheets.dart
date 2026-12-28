import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/evaluator.dart';
import '../core/models.dart';
import '../core/platform.dart';
import '../core/store.dart';
import '../services/backup_service.dart';
import '../services/notifications.dart';
import '../theme/app_theme.dart';
import 'common.dart';

Future<void> showLinkDetailSheet(
  BuildContext context, {
  required SavedLink link,
  required bool fromNote,
  String? lineId,
}) {
  final store = context.read<AppStore>();
  final t = store.strings;
  return showAppSheet(
    context,
    SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(child: SheetHandle()),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LinkThumb(
                  title: link.title,
                  imageUrl: link.imageUrl,
                  tint: link.tint,
                  size: 64,
                  radius: 12,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        link.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                          color: AppTheme.of(context).colors.text,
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
                          color: AppTheme.of(context).colors.textSecondary,
                        ),
                      ),
                      if (link.price != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            formatCurrency(link.price!, link.currency, store.showCents),
                            style: TextStyle(
                              fontFamily: 'JetBrainsMono',
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: AppTheme.of(context).colors.accent,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            PrimaryButton(
              label: fromNote ? t.t('sheet.removeFromNote') : t.t('sheet.addToNote'),
              icon: fromNote ? Icons.remove_circle_outline : Icons.add,
              danger: fromNote,
              onPressed: () {
                if (fromNote && lineId != null) {
                  store.deleteLine(store.activeNoteId, lineId);
                } else {
                  final target = store.activeNoteId;
                  if (store.insertLinkLine(target, link.id)) {
                    // Show the note right away so the new expense line is visible.
                    store.selectTab(target);
                  }
                }
                Navigator.pop(context);
              },
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _SecondaryAction(
                    icon: Icons.open_in_new,
                    label: t.t('sheet.open'),
                    onTap: () async {
                      final uri = Uri.tryParse(link.url);
                      if (uri == null) return;
                      try {
                        await launchUrl(uri, mode: LaunchMode.externalApplication);
                      } catch (_) {
                        // No browser available.
                      }
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SecondaryAction(
                    icon: Icons.copy,
                    label: t.t('sheet.copy'),
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: link.url));
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(t.t('sheet.copy')), duration: const Duration(seconds: 1)),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SecondaryAction(
                    icon: Icons.push_pin_outlined,
                    label: link.pinned ? t.t('a11y.unpinLink') : t.t('a11y.pinLink'),
                    active: link.pinned,
                    onTap: () {
                      store.toggleLinkPin(link.id);
                      Navigator.pop(context);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            TextButton.icon(
              onPressed: () {
                store.deleteLink(link.id);
                Navigator.pop(context);
              },
              icon: Icon(Icons.delete_outline, color: AppTheme.of(context).colors.danger),
              label: Text(
                t.t('sheet.delete'),
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontWeight: FontWeight.w700,
                  color: AppTheme.of(context).colors.danger,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _SecondaryAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;
  const _SecondaryAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return Material(
      color: colors.accentSoft,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: active ? Border.all(color: colors.accent, width: 1.5) : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 17, color: active ? colors.accent : colors.accentSoftText),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: active ? colors.accent : colors.accentSoftText,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showLinkEditSheet(BuildContext context, SavedLink link) {
  final store = context.read<AppStore>();
  final t = store.strings;
  final controller = TextEditingController(text: link.title);
  return showAppSheet(
    context,
    StatefulBuilder(
      builder: (context, setState) {
        final colors = AppTheme.of(context).colors;
        final canSave = controller.text.trim().isNotEmpty;
        return SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 10,
              bottom: 16 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(child: SheetHandle()),
              SheetHeader(
                title: t.t('sheet.editTitle'),
                closeLabel: t.t('sheet.close'),
                onClose: () => Navigator.pop(context),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  LinkThumb(
                    title: link.title,
                    imageUrl: link.imageUrl,
                    tint: link.tint,
                    size: 44,
                    radius: 10,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      link.domain,
                      style: TextStyle(
                        fontFamily: 'JetBrainsMono',
                        fontSize: 12,
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SectionLabel(t.t('sheet.name')),
              const SizedBox(height: 6),
              TextField(
                controller: controller,
                autofocus: true,
                maxLength: 120,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) {
                  if (canSave) {
                    store.updateLink(link.id, title: controller.text.trim());
                    Navigator.pop(context);
                  }
                },
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: colors.text,
                ),
                decoration: InputDecoration(
                  counterText: '',
                  filled: true,
                  fillColor: colors.surface,
                  hintText: t.t('sheet.namePlaceholder'),
                  hintStyle: TextStyle(color: colors.textSecondary, fontFamily: 'Manrope'),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: colors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: colors.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: colors.accent, width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: PrimaryButton(
                      label: t.t('sheet.cancel'),
                      secondary: true,
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PrimaryButton(
                      label: t.t('sheet.save'),
                      icon: Icons.check,
                      onPressed: canSave
                          ? () {
                              store.updateLink(link.id, title: controller.text.trim());
                              Navigator.pop(context);
                            }
                          : null,
                    ),
                  ),
                ],
              ),
            ],
            ),
          ),
        );
      },
    ),
  );
}

Future<void> showPriceSheet(
  BuildContext context, {
  required SavedLink link,
  required double beforeTotal,
  required double afterTotal,
  required double? beforeBalance,
  required double? afterBalance,
  required String? currency,
}) {
  final store = context.read<AppStore>();
  final t = store.strings;
  final colors = AppTheme.of(context).colors;
  final over = afterBalance != null && afterBalance < 0;
  return showAppSheet(
    context,
    SafeArea(
      top: false,
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(child: SheetHandle()),
              Row(
                children: [
                  Icon(Icons.link, size: 16, color: colors.accent),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      t.t('sheet.copied'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                        color: colors.accent,
                      ),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                LinkThumb(
                  title: link.title,
                  imageUrl: link.imageUrl,
                  tint: link.tint,
                  size: 56,
                  radius: 12,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        link.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: colors.text,
                        ),
                      ),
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
                  Text(
                    formatCurrency(link.price!, link.currency, store.showCents),
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      color: colors.accent,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: colors.surface, borderRadius: BorderRadius.circular(12)),
              child: Column(
                children: [
                  _ImpactRow(
                    label: t.t('keys.total'),
                    before: formatCurrency(beforeTotal, currency, store.showCents),
                    after: formatCurrency(afterTotal, currency, store.showCents),
                  ),
                  if (beforeBalance != null && afterBalance != null)
                    _ImpactRow(
                      label: t.t('summary.balance'),
                      before: formatCurrency(beforeBalance, currency, store.showCents),
                      after: formatCurrency(afterBalance, currency, store.showCents),
                      negative: over,
                    ),
                ],
              ),
            ),
            if (over)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  t.t('sheet.over'),
                  style: TextStyle(fontFamily: 'Manrope', fontSize: 12, color: colors.textSecondary),
                ),
              ),
            const SizedBox(height: 14),
            PrimaryButton(
              label: t.t('sheet.add'),
              icon: Icons.add,
              onPressed: () {
                final target = store.activeNoteId;
                if (store.insertLinkLine(target, link.id)) {
                  store.selectTab(target);
                }
                Navigator.pop(context);
              },
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                t.t('sheet.later'),
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: colors.textSecondary,
                ),
              ),
            ),
          ],
        ),
        ),
      ),
    ),
  );
}

class _ImpactRow extends StatelessWidget {
  final String label;
  final String before;
  final String after;
  final bool negative;
  const _ImpactRow({required this.label, required this.before, required this.after, this.negative = false});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: 'Manrope', fontSize: 13, color: colors.textSecondary),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$before  →  ',
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: 12,
                      color: colors.textSecondary,
                    ),
                  ),
                  TextSpan(
                    text: after,
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: negative ? colors.danger : colors.text,
                    ),
                  ),
                ],
              ),
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

Future<Object?> showFolderSheet(BuildContext context, {required bool pick, String? selectedId}) {
  final store = context.read<AppStore>();
  final t = store.strings;
  final controller = TextEditingController();
  return showAppSheet<Object?>(
    context,
    StatefulBuilder(
      builder: (context, setState) {
        final colors = AppTheme.of(context).colors;
        return SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 10,
              bottom: 20 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(child: SheetHandle()),
              SheetHeader(
                title: pick ? t.t('folders.moveTo') : t.t('folders.new'),
                subtitle: pick ? t.t('folders.moveHint') : t.t('folders.newHint'),
                closeLabel: t.t('sheet.close'),
                onClose: () => Navigator.pop(context),
              ),
              if (pick)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 250),
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      _FolderRow(
                        label: t.t('folders.none'),
                        icon: Icons.close,
                        selected: selectedId == null,
                        onTap: () {
                          Navigator.pop(context, '__none__');
                        },
                      ),
                      ...store.folders.map((folder) => _FolderRow(
                            label: folder.name,
                            icon: Icons.folder_outlined,
                            selected: selectedId == folder.id,
                            onTap: () => Navigator.pop(context, folder.id),
                          )),
                    ],
                  ),
                ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: controller,
                      autofocus: !pick,
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (_) => _create(context, store, controller.text, pick),
                      decoration: InputDecoration(
                        hintText: t.t('folders.namePlaceholder'),
                        filled: true,
                        fillColor: colors.surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: colors.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: colors.border),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 48,
                    height: 48,
                    child: Material(
                      color: colors.accent,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: controller.text.trim().isEmpty
                            ? null
                            : () => _create(context, store, controller.text, pick),
                        child: const Icon(Icons.add, color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ],
            ),
          ),
        );
      },
    ),
  );
}

void _create(BuildContext context, AppStore store, String name, bool pick) {
  final id = store.addFolder(name);
  if (id == null) return;
  Navigator.pop(context, id);
}

class _FolderRow extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  const _FolderRow({required this.label, required this.icon, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return Material(
      color: selected ? colors.card : colors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 48,
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? colors.accent : colors.divider),
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: selected ? colors.accent : colors.textSecondary),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  label,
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
              if (selected) Icon(Icons.check, size: 18, color: colors.accent),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showBackupSheet(BuildContext context) {
  return showAppSheet(
    context,
    _BackupSheetContent(key: const ValueKey('backup-sheet')),
  );
}

class _BackupSheetContent extends StatefulWidget {
  const _BackupSheetContent({super.key});

  @override
  State<_BackupSheetContent> createState() => _BackupSheetContentState();
}

class _BackupSheetContentState extends State<_BackupSheetContent> {
  bool busy = false;
  String? status;
  String? error;

  Future<void> _export(AppStore store) async {
    final t = store.strings;
    setState(() {
      busy = true;
      status = null;
      error = null;
    });
    try {
      final contents = serializeBackup(store);
      final delivered = await deliverBackupFile(contents, backupFileName());
      if (delivered && mounted) {
        setState(() => status = t.t(isDesktop ? 'backup.exportedDesktop' : 'backup.exported'));
      }
    } catch (_) {
      if (mounted) setState(() => error = t.t('backup.error'));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _import(AppStore store) async {
    final t = store.strings;
    setState(() {
      busy = true;
      status = null;
      error = null;
    });
    try {
      final text = await pickBackupText();
      if (text == null) return;
      final data = parseBackup(text);
      if (!mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        useSafeArea: true,
        builder: (context) => AlertDialog(
          title: Text(t.t('backup.replaceTitle')),
          content: Text(t.t('backup.replaceBody')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: Text(t.t('backup.cancel'))),
            TextButton(onPressed: () => Navigator.pop(context, true), child: Text(t.t('backup.restore'))),
          ],
        ),
      );
      if (confirmed != true) return;
      store.replaceAll(data);
      unawaited(NotificationService.sync(store.calendarEntries, store.strings));
      if (mounted) setState(() => status = t.t('backup.imported'));
    } on BackupException catch (e) {
      if (mounted) {
        setState(() => error = e.code == 'version'
            ? t.t('backup.newer')
            : e.code == 'too-large'
                ? t.t('backup.tooLarge')
                : t.t('backup.invalid'));
      }
    } catch (_) {
      if (mounted) setState(() => error = t.t('backup.error'));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final t = store.strings;
    final colors = AppTheme.of(context).colors;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(child: SheetHandle()),
            SheetHeader(
              title: t.t('backup.title'),
              subtitle: t.t('backup.subtitle'),
              closeLabel: t.t('backup.close'),
              onClose: () => Navigator.pop(context),
            ),
            const SizedBox(height: 16),
            PrimaryButton(
              label: t.t('backup.save'),
              icon: isDesktop ? Icons.save_alt : Icons.ios_share,
              onPressed: busy ? null : () => _export(store),
            ),
            const SizedBox(height: 6),
            Text(
              t.t(isDesktop ? 'backup.saveHintDesktop' : 'backup.saveHint'),
              style: TextStyle(fontFamily: 'Manrope', fontSize: 12, color: colors.textSecondary),
            ),
            const SizedBox(height: 14),
            PrimaryButton(
              label: t.t('backup.load'),
              icon: Icons.download_outlined,
              secondary: true,
              onPressed: busy ? null : () => _import(store),
            ),
            const SizedBox(height: 6),
            Text(
              t.t('backup.loadHint'),
              style: TextStyle(fontFamily: 'Manrope', fontSize: 12, color: colors.textSecondary),
            ),
            if (busy) ...[
              const SizedBox(height: 16),
              Center(child: CircularProgressIndicator(color: colors.accent)),
            ],
            if (status != null) ...[
              const SizedBox(height: 14),
              Text(
                status!,
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 13, color: colors.income),
              ),
            ],
            if (error != null) ...[
              const SizedBox(height: 14),
              Text(
                error!,
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 13, color: colors.danger),
              ),
            ],
            const SizedBox(height: 16),
              Text(
                t.t('backup.privacy'),
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'Manrope', fontSize: 12, color: colors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
