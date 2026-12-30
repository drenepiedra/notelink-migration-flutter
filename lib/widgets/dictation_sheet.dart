import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/dictation_text.dart';
import '../core/platform.dart';
import '../core/store.dart';
import '../services/offline_dictation.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// How the dictation sheet ended: with a text, or (without one) with the
/// person asking for the system's dictation.
class DictationOutcome {
  final DictationResult? result;
  const DictationOutcome(this.result);
}

/// Null when the person closed it.
Future<DictationOutcome?> showDictationSheet(BuildContext context) =>
    showAppSheet<DictationOutcome>(context, const DictationSheet());

enum _Stage { preparing, offer, downloading, listening, writing, message }

class DictationSheet extends StatefulWidget {
  const DictationSheet({super.key});

  @override
  State<DictationSheet> createState() => _DictationSheetState();
}

class _DictationSheetState extends State<DictationSheet> {
  /// Silence after the last new word that ends the dictation by itself.
  static const Duration _pause = Duration(milliseconds: 2500);

  /// Without a single word, it stops listening after this.
  static const Duration _nothing = Duration(seconds: 10);

  static String get _noMicrophone => isDesktop ? 'money.voiceNoMicDesktop' : 'money.voiceNoMic';

  _Stage _stage = _Stage.preparing;
  double _level = 0;
  String _message = '';
  LiveTranscript _live = LiveTranscript();
  Timer? _silence;

  @override
  void initState() {
    super.initState();
    OfflineDictation.listen(_onEvent);
    _begin();
  }

  @override
  void dispose() {
    _silence?.cancel();
    OfflineDictation.listen(null);
    if (_stage == _Stage.listening || _stage == _Stage.preparing) {
      unawaited(OfflineDictation.cancel().catchError((_) {}));
    }
    super.dispose();
  }

  void _show(_Stage stage, [String message = '']) {
    if (!mounted) return;
    setState(() {
      _stage = stage;
      _message = message;
    });
  }

  Future<void> _begin() async {
    if (!await OfflineDictation.isReady()) {
      if (OfflineDictation.isDownloading) {
        await _download();
      } else {
        _show(_Stage.offer);
      }
      return;
    }
    if (mounted) await _listen();
  }

  Future<void> _download() async {
    _show(_Stage.downloading);
    try {
      await OfflineDictation.download();
    } catch (_) {
      _show(_Stage.offer, 'money.voiceGetFailed');
      return;
    }
    if (mounted) await _listen();
  }

  Future<void> _listen() async {
    final language = context.read<AppStore>().language;
    _live = LiveTranscript();
    _level = 0;
    _show(_Stage.preparing);
    try {
      if (!await OfflineDictation.askPermission()) {
        _show(_Stage.message, _noMicrophone);
        return;
      }
      if (!mounted) return;
      await OfflineDictation.start(language);
      if (!mounted) {
        // Closed meanwhile, maybe before there was something to cancel.
        await OfflineDictation.cancel();
        return;
      }
      _show(_Stage.listening);
      _silence = Timer(_nothing, _finish);
    } on PlatformException catch (e) {
      _show(_Stage.message, isDesktop && e.code == 'microphone' ? _noMicrophone : 'money.voiceFailed');
    } catch (_) {
      _show(_Stage.message, 'money.voiceFailed');
    }
  }

  Future<void> _onEvent(MethodCall call) async {
    if (!mounted) return;
    switch (call.method) {
      case 'level':
        setState(() => _level = ((call.arguments as num).toDouble() * 8).clamp(0, 1).toDouble());
      case 'words':
        final before = _live.text;
        _live.add(jsonDecode(call.arguments as String) as List);
        if (_live.text != before) {
          setState(() {});
          _silence?.cancel();
          _silence = Timer(_pause, _finish);
        }
      case 'full':
        await _finish();
      case 'failed':
        _silence?.cancel();
        _show(_Stage.message, 'money.voiceFailed');
        await OfflineDictation.cancel();
      case 'cancelled':
        _silence?.cancel();
        _stage = _Stage.message;
        Navigator.of(context).pop();
    }
  }

  Future<void> _finish() async {
    if (!mounted || _stage != _Stage.listening) return;
    _silence?.cancel();
    _show(_Stage.writing);
    try {
      final result = await OfflineDictation.stop(live: _live.text);
      if (!mounted) return;
      if (result == null) {
        _show(_Stage.message, 'money.voiceNothing');
      } else {
        Navigator.of(context).pop(DictationOutcome(result));
      }
    } catch (_) {
      _show(_Stage.message, 'money.voiceFailed');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppStore>().strings;
    final colors = AppTheme.of(context).colors;
    final title = switch (_stage) {
      _Stage.preparing => t.t('money.voicePreparing'),
      _Stage.offer || _Stage.downloading => t.t('money.voiceGetTitle'),
      _Stage.listening => t.t('money.voiceSpeak'),
      _Stage.writing => t.t('money.voiceWriting'),
      _Stage.message => t.t('money.voice'),
    };
    final live = _live.text;
    final body = switch (_stage) {
      _Stage.offer || _Stage.downloading => t.t('money.voiceGetBody'),
      _Stage.message => t.t(_message),
      _ when live.isNotEmpty => live,
      _Stage.listening => t.t('money.voiceListening'),
      _ => '',
    };
    final spoken = live.isNotEmpty && (_stage == _Stage.listening || _stage == _Stage.writing);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: SheetHandle()),
          const SizedBox(height: 14),
          Center(child: _Mic(level: _stage == _Stage.listening ? _level : 0, active: _stage == _Stage.listening)),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w800, fontSize: 18, color: colors.text),
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Text(
              body,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontWeight: spoken ? FontWeight.w700 : FontWeight.w500,
                fontSize: spoken ? 18 : 14.5,
                height: 1.4,
                color: spoken ? colors.text : colors.textSecondary,
              ),
            ),
          ),
          if (_stage == _Stage.offer && _message.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              t.t(_message),
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 13.5, color: colors.danger),
            ),
          ],
          const SizedBox(height: 14),
          if (_stage == _Stage.downloading)
            ValueListenableBuilder(
              valueListenable: OfflineDictation.progress,
              builder: (context, progress, _) => Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                      color: colors.accent,
                      backgroundColor: colors.surface,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    t.t('money.voiceGetting', {'percent': '${(progress * 100).floor()}'}),
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            )
          else
            PrimaryButton(
              label: switch (_stage) {
                _Stage.offer => t.t('money.voiceGet'),
                _Stage.message => t.t('money.voiceRetry'),
                _ => t.t('money.voiceDone'),
              },
              icon: _stage == _Stage.offer ? Icons.download_rounded : null,
              onPressed: switch (_stage) {
                _Stage.offer => _download,
                _Stage.message => _listen,
                _Stage.listening => _finish,
                _ => null,
              },
            ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: _stage == _Stage.writing ? null : () => Navigator.of(context).pop(const DictationOutcome(null)),
            style: TextButton.styleFrom(minimumSize: const Size(44, 44), foregroundColor: colors.textSecondary),
            child: Text(
              t.t(isDesktop ? 'money.voiceUseSystem' : 'money.voiceUseGoogle'),
              style: const TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }
}

class _Mic extends StatelessWidget {
  final double level;
  final bool active;
  const _Mic({required this.level, required this.active});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return SizedBox.square(
      dimension: 96,
      child: Center(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          width: 64 + 32 * level,
          height: 64 + 32 * level,
          decoration: BoxDecoration(color: active ? colors.accent : colors.surface, shape: BoxShape.circle),
          child: Icon(Icons.mic_rounded, size: 30, color: active ? colors.white : colors.textSecondary),
        ),
      ),
    );
  }
}
