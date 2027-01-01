import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:provider/provider.dart';

import '../core/evaluator.dart';
import '../core/amounts.dart';
import '../core/sheet_parser.dart';
import '../core/time_utils.dart';
import '../core/models.dart';
import '../core/platform.dart';
import '../core/store.dart';
import '../services/desktop_bridge.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// Camera screen with a centered frame. Takes a photo (or picks one) of a
/// sheet with handwritten expenses or a receipt, reads it with on-device
/// OCR, finds every expense line and, after a review, puts them in a note.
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
    // The computer apps read photos from disk with the system's OCR.
    if (isDesktop) return;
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
        // 1080p: at 720p the letters of a full page are too small to read.
        ResolutionPreset.veryHigh,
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
    if (_busy || controller == null || !controller.value.isInitialized) return;
    HapticFeedback.selectionClick();
    setState(() {
      _busy = true;
      _message = null;
    });
    XFile? shot;
    try {
      shot = await controller.takePicture();
      await _readPhoto(shot.path);
    } catch (_) {
      // The camera or the reader broke: don't blame the light or the writing.
      _failed('receipt.readFailed');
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

  /// Picks an existing photo through the system picker (no storage
  /// permission needed).
  Future<void> _pickPhoto() async {
    if (_busy) return;
    HapticFeedback.selectionClick();
    try {
      final file = await FilePicker.pickFile(type: FileType.image);
      if (file == null || !mounted) return;
      setState(() {
        _busy = true;
        _message = null;
      });
      await _readPhoto(file.xFile.path);
    } on PlatformException catch (e) {
      _failed(e.code == 'unavailable' ? 'receipt.noOcr' : 'receipt.readFailed');
    } catch (_) {
      _failed('receipt.readFailed');
    }
  }

  void _failed([String key = 'receipt.noTotal']) {
    if (!mounted) return;
    HapticFeedback.vibrate();
    setState(() {
      _busy = false;
      _message = context.read<AppStore>().strings.t(key);
    });
  }

  Future<void> _readPhoto(String path) async {
    if (isDesktop) return _reviewLines(await DesktopBridge.recognizeText(path));
    final recognizer = _recognizer;
    if (recognizer == null) return _failed('receipt.readFailed');
    final recognized = await recognizer.processImage(InputImage.fromFilePath(path));
    final lines = straightenLines([
      for (final block in recognized.blocks)
        for (final line in block.lines) (text: line.text, corners: line.cornerPoints),
    ]);
    await _reviewLines(lines, fallback: recognized.text);
  }

  Future<void> _reviewLines(List<OcrLine> lines, {String fallback = ''}) async {
    final rows = lines.isEmpty ? fallback.split('\n') : groupOcrRows(lines);
    final scan = parseExpenseSheet(rows);
    if (!mounted) return;
    if (scan.isEmpty) return _failed();
    HapticFeedback.mediumImpact();
    setState(() => _busy = false);
    final saved = await showAppSheet<bool>(context, ScanReviewSheet(scan: scan));
    if (saved == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final t = store.strings;
    if (isDesktop) return _buildDesktop(context, store);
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
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 96,
                            child: IconButton(
                              tooltip: t.t('receipt.gallery'),
                              onPressed: _busy ? null : _pickPhoto,
                              icon: const Icon(Icons.photo_library_outlined, size: 28, color: Colors.white),
                            ),
                          ),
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
                          const SizedBox(width: 96),
                        ],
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

  /// Computers have no phone-like camera: pick the photo from disk.
  Widget _buildDesktop(BuildContext context, AppStore store) {
    final t = store.strings;
    final colors = AppTheme.of(context).colors;
    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.chevron_left, size: 24, color: colors.text),
          tooltip: t.t('a11y.back'),
          onPressed: () => Navigator.of(context).pop(),
        ),
        titleSpacing: 0,
        title: Text(
          t.t('receipt.title'),
          style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w800, fontSize: 20, color: colors.text),
        ),
        backgroundColor: colors.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 48),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.document_scanner_outlined, size: 44, color: colors.accent),
                const SizedBox(height: 16),
                Text(
                  _message ?? t.t('receipt.desktopHint'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 14,
                    height: 1.4,
                    color: _message == null ? colors.textSecondary : colors.danger,
                  ),
                ),
                const SizedBox(height: 20),
                PrimaryButton(
                  label: t.t(_busy ? 'receipt.scanning' : 'receipt.gallery'),
                  icon: Icons.photo_library_outlined,
                  onPressed: _busy ? null : _pickPhoto,
                ),
              ],
            ),
          ),
        ),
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


/// Review of the expenses found on the photo before they become a note.
class ScanReviewSheet extends StatefulWidget {
  final SheetScan scan;
  const ScanReviewSheet({super.key, required this.scan});

  @override
  State<ScanReviewSheet> createState() => ScanReviewSheetState();
}

class ScanReviewSheetState extends State<ScanReviewSheet> {
  late final TextEditingController _title;
  late final List<TextEditingController> _lines;
  late final List<bool> _selected;

  @override
  void initState() {
    super.initState();
    final store = context.read<AppStore>();
    final t = store.strings;
    final scan = widget.scan;
    final fallback = t.t('receipt.defaultTitle', {
      'date': dateLabel(DateTime.now().millisecondsSinceEpoch, store.language),
    });
    _title = TextEditingController(text: scan.title ?? scan.storeName ?? fallback);
    _lines = [for (final item in scan.items) TextEditingController(text: item.text)];
    _selected = [for (final item in scan.items) item.selected];
  }

  @override
  void dispose() {
    _title.dispose();
    for (final c in _lines) {
      c.dispose();
    }
    super.dispose();
  }

  List<String> _chosen() => [
        for (var i = 0; i < _lines.length; i++)
          if (_selected[i] && _lines[i].text.trim().isNotEmpty) _lines[i].text.trim(),
      ];

  void _create() {
    final store = context.read<AppStore>();
    final t = store.strings;
    final chosen = _chosen();
    if (chosen.isEmpty) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final name = _title.text.trim().isEmpty ? t.t('note.untitled') : _title.text.trim();
    final lines = <NoteLine>[
      NoteLine(id: uid('line'), kind: LineKind.text, text: name, createdAt: now),
      for (final text in chosen) NoteLine(id: uid('line'), kind: LineKind.text, text: text, createdAt: now),
      NoteLine(id: uid('line'), kind: LineKind.text, text: t.t('keys.total')),
    ];
    store.addNote(name: name, lines: lines);
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(t.t('receipt.created', {'note': name, 'count': '${chosen.length}'}))),
    );
    Navigator.pop(context, true);
  }

  void _addToCurrent() {
    final store = context.read<AppStore>();
    final t = store.strings;
    final chosen = _chosen();
    final note = store.activeNote;
    if (chosen.isEmpty || note == null) return;
    for (final text in chosen) {
      store.insertTextLine(note.id, text);
    }
    store.selectTab(note.id);
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(t.t('receipt.added', {'note': note.name, 'count': '${chosen.length}'}))),
    );
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final t = store.strings;
    final colors = AppTheme.of(context).colors;
    final scan = widget.scan;
    var sum = 0.0;
    final amounts = <double?>[];
    for (var i = 0; i < _lines.length; i++) {
      final analysis = analyzeLine(_lines[i].text, EvalContext());
      final value = analysis.kind == AmountKind.money ? analysis.value : null;
      amounts.add(value);
      if (_selected[i] && value != null && !isIncomeLine(_lines[i].text)) sum += value;
    }
    final current = store.activeNote;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.88),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: SheetHandle()),
                  SheetHeader(
                    title: t.t('receipt.reviewTitle'),
                    subtitle: t.t('receipt.reviewSubtitle'),
                    closeLabel: t.t('common.close'),
                    onClose: () => Navigator.pop(context, false),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _title,
                    style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w800, fontSize: 17, color: colors.text),
                    decoration: InputDecoration(labelText: t.t('receipt.noteName'), isDense: true),
                  ),
                  const SizedBox(height: 6),
                ],
              ),
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: _lines.length,
                itemBuilder: (context, i) => Row(
                  children: [
                    Checkbox(
                      value: _selected[i],
                      onChanged: (v) => setState(() => _selected[i] = v ?? false),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _lines[i],
                        onChanged: (_) => setState(() {}),
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 15,
                          color: _selected[i] ? colors.text : colors.textSecondary,
                          decoration: _selected[i] ? null : TextDecoration.lineThrough,
                        ),
                        decoration: const InputDecoration(isDense: true, border: InputBorder.none),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (amounts[i] != null)
                      Text(
                        formatCurrency(amounts[i]!, null, store.showCents),
                        style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 13, color: colors.textSecondary),
                      ),
                    const SizedBox(width: 8),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (scan.writtenTotal != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(
                        t.t('receipt.writtenTotal', {
                          'total': formatCurrency(scan.writtenTotal!, null, store.showCents),
                          'sum': formatCurrency(sum, null, store.showCents),
                        }),
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 12,
                          color: (sum - scan.writtenTotal!).abs() < 1 ? colors.textSecondary : colors.danger,
                        ),
                      ),
                    ),
                  PrimaryButton(
                    label: t.t('receipt.createNote'),
                    icon: Icons.note_add_outlined,
                    onPressed: _chosen().isEmpty ? null : _create,
                  ),
                  if (current != null) ...[
                    const SizedBox(height: 8),
                    PrimaryButton(
                      label: t.t('receipt.addToCurrent', {'note': current.name}),
                      secondary: true,
                      onPressed: _chosen().isEmpty ? null : _addToCurrent,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
