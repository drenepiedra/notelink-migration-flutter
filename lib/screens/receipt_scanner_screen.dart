import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:provider/provider.dart';

import '../core/evaluator.dart';
import '../core/receipt_parser.dart';
import '../core/store.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Camera screen with a centered receipt frame. Takes a photo, reads the
/// receipt with on-device OCR, detects the total and adds it as a new line
/// to the active note.
class ReceiptScannerScreen extends StatefulWidget {
  const ReceiptScannerScreen({super.key});

  @override
  State<ReceiptScannerScreen> createState() => _ReceiptScannerScreenState();
}

class _ReceiptScannerScreenState extends State<ReceiptScannerScreen> {
  CameraController? _controller;
  TextRecognizer? _recognizer;
  bool _initializing = true;
  bool _busy = false;
  String? _errorKey;
  String? _message;
  FlashMode _flashMode = FlashMode.off;

  @override
  void initState() {
    super.initState();
    _recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    unawaited(_initCamera());
  }

  @override
  void dispose() {
    final controller = _controller;
    if (controller != null) {
      unawaited(controller.dispose().catchError((Object _) {}));
    }
    final recognizer = _recognizer;
    if (recognizer != null) {
      unawaited(recognizer.close().catchError((Object _) {}));
    }
    super.dispose();
  }

  Future<void> _initCamera() async {
    if (mounted) {
      setState(() {
        _initializing = true;
        _errorKey = null;
      });
    }
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (mounted) {
          setState(() {
            _initializing = false;
            _errorKey = 'receipt.noCamera';
          });
        }
        return;
      }
      final back = cameras.where((c) => c.lensDirection == CameraLensDirection.back).toList();
      final camera = back.isNotEmpty ? back.first : cameras.first;
      final controller = CameraController(
        camera,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      final previous = _controller;
      setState(() {
        _controller = controller;
        _flashMode = FlashMode.off;
        _initializing = false;
      });
      await previous?.dispose();
    } on CameraException catch (error) {
      if (!mounted) return;
      final denied = error.code == 'CameraAccessDenied' ||
          error.code == 'CameraAccessDeniedWithoutPrompt' ||
          error.code == 'CameraAccessRestricted';
      setState(() {
        _initializing = false;
        _errorKey = denied ? 'receipt.permission' : 'receipt.noCamera';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _errorKey = 'receipt.noCamera';
      });
    }
  }

  Future<void> _toggleFlash() async {
    final controller = _controller;
    if (_busy || controller == null || !controller.value.isInitialized) return;
    final next = _flashMode == FlashMode.off ? FlashMode.torch : FlashMode.off;
    try {
      await controller.setFlashMode(next);
      if (mounted) setState(() => _flashMode = next);
    } catch (_) {
      // Device without flash: keep the previous mode silently.
    }
  }

  Future<void> _scanReceipt() async {
    final controller = _controller;
    final recognizer = _recognizer;
    if (_busy || controller == null || !controller.value.isInitialized || recognizer == null) return;
    final store = context.read<AppStore>();
    final t = store.strings;
    HapticFeedback.selectionClick();
    setState(() {
      _busy = true;
      _message = null;
    });
    XFile? shot;
    try {
      shot = await controller.takePicture();
      final input = InputImage.fromFilePath(shot.path);
      final recognized = await recognizer.processImage(input);
      final result = parseReceiptText(
        recognized.text,
        fallbackLabel: t.t('receipt.defaultLabel'),
      );
      if (!mounted) return;
      if (result == null) {
        HapticFeedback.vibrate();
        setState(() {
          _busy = false;
          _message = t.t('receipt.noTotal');
        });
        return;
      }
      if (store.notes.isEmpty) store.createNote();
      var noteId = store.activeNoteId;
      if (store.noteById(noteId) == null) noteId = store.notes.last.id;
      final lineText = result.lineText(t.t('receipt.defaultLabel'));
      final lineId = store.insertTextLine(noteId, lineText);
      if (lineId == null) {
        setState(() {
          _busy = false;
          _message = t.t('receipt.noTotal');
        });
        return;
      }
      store.selectTab(noteId);
      HapticFeedback.mediumImpact();
      setState(() => _busy = false);
      final noteName = store.noteById(noteId)?.name ?? t.t('note.untitled');
      unawaited(_showResult(result, noteId: noteId, lineId: lineId, lineText: lineText, noteName: noteName));
    } catch (_) {
      if (!mounted) return;
      HapticFeedback.vibrate();
      setState(() {
        _busy = false;
        _message = t.t('receipt.noTotal');
      });
    } finally {
      if (shot != null) {
        try {
          final file = File(shot.path);
          if (file.existsSync()) file.deleteSync();
        } catch (_) {
          // Temp file cleanup is best effort.
        }
      }
    }
  }

  Future<void> _showResult(
    ReceiptResult result, {
    required String noteId,
    required String lineId,
    required String lineText,
    required String noteName,
  }) async {
    if (!mounted) return;
    final store = context.read<AppStore>();
    final t = store.strings;
    final colors = AppTheme.of(context).colors;
    final navigator = Navigator.of(context);
    await showAppSheet<void>(
      context,
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(child: SheetHandle()),
              SheetHeader(
                title: t.t('receipt.detected'),
                subtitle: t.t('receipt.addedTo', {'note': noteName}),
                closeLabel: t.t('common.close'),
                onClose: () => Navigator.of(context).pop(),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      result.label.trim().isEmpty ? t.t('receipt.defaultLabel') : result.label,
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: colors.text,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      formatCurrency(result.total, result.currencyCode, true),
                      style: TextStyle(
                        fontFamily: 'JetBrainsMono',
                        fontWeight: FontWeight.w700,
                        fontSize: 26,
                        color: colors.accent,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      t.t('receipt.lineAdded'),
                      style: TextStyle(fontFamily: 'Manrope', fontSize: 12, color: colors.textSecondary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      lineText,
                      style: TextStyle(
                        fontFamily: 'JetBrainsMono',
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: colors.text,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: PrimaryButton(
                      label: t.t('receipt.undo'),
                      secondary: true,
                      onPressed: () {
                        store.deleteLine(noteId, lineId);
                        Navigator.of(context).pop();
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PrimaryButton(
                      label: t.t('receipt.done'),
                      icon: Icons.check,
                      onPressed: () {
                        Navigator.of(context).pop();
                        navigator.pop();
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  t.t('receipt.scanAnother'),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final t = store.strings;
    final controller = _controller;
    final ready = !_initializing && _errorKey == null && controller != null && controller.value.isInitialized;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (ready) _CameraCover(controller: controller) else const ColoredBox(color: Color(0xFF0B0D10)),
          if (ready)
            IgnorePointer(
              child: CustomPaint(
                painter: _ReceiptFramePainter(
                  hint: t.t('receipt.hint'),
                ),
              ),
            ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        tooltip: t.t('a11y.back'),
                        icon: const Icon(Icons.close, size: 26, color: Colors.white),
                      ),
                      Expanded(
                        child: Text(
                          t.t('receipt.title'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Manrope',
                            fontWeight: FontWeight.w800,
                            fontSize: 18,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      if (ready)
                        IconButton(
                          onPressed: _busy ? null : _toggleFlash,
                          tooltip: _flashMode == FlashMode.off ? t.t('receipt.flashOn') : t.t('receipt.flashOff'),
                          icon: Icon(
                            _flashMode == FlashMode.off ? Icons.flash_off_rounded : Icons.flash_on_rounded,
                            size: 22,
                            color: Colors.white,
                          ),
                        )
                      else
                        const SizedBox(width: 48),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Text(
                    t.t('receipt.subtitle'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 13,
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                ),
                const Spacer(),
                if (_message != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _message!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Manrope',
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Semantics(
                        button: true,
                        label: t.t('receipt.scan'),
                        child: GestureDetector(
                          onTap: _busy || !ready ? null : _scanReceipt,
                          child: Container(
                            width: 78,
                            height: 78,
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 3.5),
                            ),
                            child: Container(
                              decoration: BoxDecoration(
                                color: ready && !_busy ? Colors.white : Colors.white54,
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: _busy
                                  ? const SizedBox(
                                      width: 30,
                                      height: 30,
                                      child: CircularProgressIndicator(strokeWidth: 3),
                                    )
                                  : null,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _busy ? t.t('receipt.scanning') : t.t('receipt.scan'),
                        style: const TextStyle(
                          fontFamily: 'Manrope',
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_initializing)
            const Center(child: CircularProgressIndicator(color: Colors.white))
          else if (_errorKey != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1A1D21),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.no_photography_outlined, size: 34, color: Colors.white70),
                      const SizedBox(height: 12),
                      Text(
                        t.t(_errorKey!),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Manrope',
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                          height: 1.35,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 14),
                      PrimaryButton(
                        label: t.t('receipt.retry'),
                        icon: Icons.refresh,
                        onPressed: _initCamera,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (_busy && ready)
            IgnorePointer(
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.66),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        t.t('receipt.scanning'),
                        style: const TextStyle(
                          fontFamily: 'Manrope',
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CameraCover extends StatelessWidget {
  final CameraController controller;
  const _CameraCover({required this.controller});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final previewSize = controller.value.previewSize;
        if (previewSize == null) return const SizedBox.expand();
        final portrait = MediaQuery.orientationOf(context) == Orientation.portrait;
        final w = portrait ? previewSize.height : previewSize.width;
        final h = portrait ? previewSize.width : previewSize.height;
        final scale = math.max(constraints.maxWidth / w, constraints.maxHeight / h);
        return ClipRect(
          child: Transform.scale(
            scale: scale,
            alignment: Alignment.center,
            child: Center(
              child: SizedBox(
                width: w,
                height: h,
                child: CameraPreview(controller),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Dims everything outside the receipt frame and paints the frame + hint.
class _ReceiptFramePainter extends CustomPainter {
  final String hint;
  const _ReceiptFramePainter({required this.hint});

  Rect _frame(Size size) {
    final width = math.min(size.width * 0.84, 380.0);
    final height = math.min(size.height * 0.54, width * 1.5);
    return Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.46),
      width: width,
      height: height,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = _frame(size);
    final radius = const Radius.circular(18);
    final outside = Path.combine(
      PathOperation.difference,
      Path()..addRect(Offset.zero & size),
      Path()..addRRect(RRect.fromRectAndRadius(rect, radius)),
    );
    canvas.drawPath(outside, Paint()..color = Colors.black.withValues(alpha: 0.52));
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, radius),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..color = Colors.white.withValues(alpha: 0.94),
    );
    final painter = TextPainter(
      text: TextSpan(
        text: hint,
        style: TextStyle(
          fontFamily: 'Manrope',
          fontWeight: FontWeight.w700,
          fontSize: 13,
          color: Colors.white.withValues(alpha: 0.95),
          shadows: const [Shadow(color: Colors.black54, blurRadius: 6)],
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: size.width - 48);
    final hintTop = math.min(rect.bottom + 12, size.height - 150);
    painter.paint(canvas, Offset((size.width - painter.width) / 2, hintTop));
  }

  @override
  bool shouldRepaint(covariant _ReceiptFramePainter oldDelegate) => oldDelegate.hint != hint;
}
