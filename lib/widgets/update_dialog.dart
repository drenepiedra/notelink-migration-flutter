import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/store.dart';
import '../core/version.dart';
import '../services/updates.dart';
import '../theme/app_theme.dart';

/// Looks for a new version and offers it in a small dialog. On its own it says
/// nothing when there is no news; [manual] is the button in Settings, which
/// always answers.
Future<void> checkForUpdates(BuildContext context, {bool manual = false}) async {
  final t = context.read<AppStore>().strings;
  final messenger = ScaffoldMessenger.of(context);
  AppUpdate? update;
  try {
    update = await UpdateService.check();
    if (update != null && !manual && await UpdateService.isSnoozed(update)) return;
  } catch (_) {
    if (manual) messenger.showSnackBar(SnackBar(content: Text(t.t('updates.checkError'))));
    return;
  }
  if (update == null) {
    if (manual) messenger.showSnackBar(SnackBar(content: Text(t.t('updates.latest', {'version': appVersion}))));
    return;
  }
  // On its own, never on top of another screen or dialog: it can wait.
  if (!context.mounted || !manual && !(ModalRoute.of(context)?.isCurrent ?? false)) return;
  await showUpdateDialog(context, update);
}

Future<void> showUpdateDialog(BuildContext context, AppUpdate update) async {
  final accepted = await showDialog<bool>(
    context: context,
    barrierColor: AppTheme.of(context).colors.scrim,
    builder: (_) => UpdateDialog(update: update),
  );
  if (accepted != true) await UpdateService.remindLater(update);
}

enum _Step { offer, downloading, steps, failed }

class UpdateDialog extends StatefulWidget {
  final AppUpdate update;

  /// Windows installs by itself. A Mac app cannot replace itself, so there the
  /// browser downloads it and the dialog says what to do.
  final bool? installsItself;
  const UpdateDialog({super.key, required this.update, this.installsItself});

  @override
  State<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<UpdateDialog> {
  _Step _step = _Step.offer;
  double _progress = 0;

  bool get _installsItself => widget.installsItself ?? Platform.isWindows;

  Future<void> _update() async {
    if (!_installsItself) {
      await _openDownload();
      return;
    }
    final store = context.read<AppStore>();
    setState(() {
      _step = _Step.downloading;
      _progress = 0;
    });
    try {
      final file = await UpdateService.download(
        widget.update,
        onProgress: (value) {
          if (mounted) setState(() => _progress = value);
        },
        cancelled: () => !mounted,
      );
      if (file == null || !mounted) return;
      await UpdateService.install(file, beforeExit: store.flush);
    } catch (_) {
      if (mounted) setState(() => _step = _Step.failed);
    }
  }

  Future<void> _openDownload() async {
    var opened = false;
    try {
      opened = await launchUrl(widget.update.file, mode: LaunchMode.externalApplication);
    } catch (_) {
      // No browser available.
    }
    if (mounted) setState(() => _step = opened ? _Step.steps : _Step.failed);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppStore>().strings;
    final colors = AppTheme.of(context).colors;
    final body = TextStyle(fontFamily: 'Manrope', fontSize: 14, height: 1.45, color: colors.textSecondary);
    final notes = widget.update.notes[context.read<AppStore>().language] ?? '';

    final (String title, Widget content, List<Widget> actions) = switch (_step) {
      _Step.offer => (
          t.t('updates.title'),
          Text(notes, style: body),
          [
            _button(colors, t.t('updates.later'), () => Navigator.pop(context, false)),
            _button(colors, t.t('updates.update'), _update, primary: true),
          ],
        ),
      _Step.downloading => (
          t.t(_progress < 1 ? 'updates.downloading' : 'updates.installing'),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: _progress,
                  minHeight: 6,
                  color: colors.accent,
                  backgroundColor: colors.divider,
                ),
              ),
              const SizedBox(height: 12),
              Text(t.t('updates.restarts'), style: body),
            ],
          ),
          [_button(colors, t.t('sheet.cancel'), () => Navigator.pop(context, false))],
        ),
      _Step.steps => (
          t.t('updates.stepsTitle'),
          Text(t.t('updates.steps'), style: body),
          [_button(colors, t.t('updates.done'), () => Navigator.pop(context, true), primary: true)],
        ),
      _Step.failed => (
          t.t('updates.failedTitle'),
          Text(t.t('updates.failed'), style: body),
          [
            _button(colors, t.t('updates.later'), () => Navigator.pop(context, false)),
            _button(colors, t.t('updates.retry'), _update, primary: true),
          ],
        ),
    };

    return Dialog(
      backgroundColor: colors.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(11),
                    child: Image.asset('assets/images/app_icon.png', width: 44, height: 44),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontWeight: FontWeight.w800,
                            fontSize: 17,
                            color: colors.text,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$appVersion → ${widget.update.version}',
                          style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 12, color: colors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              content,
              const SizedBox(height: 18),
              Wrap(alignment: WrapAlignment.end, spacing: 8, runSpacing: 8, children: actions),
            ],
          ),
        ),
      ),
    );
  }

  Widget _button(AppColors colors, String label, VoidCallback onPressed, {bool primary = false}) => TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          backgroundColor: primary ? colors.accent : null,
          foregroundColor: primary ? onAccent(colors) : colors.textSecondary,
          minimumSize: const Size(0, 42),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: Text(label, style: const TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 14)),
      );
}
