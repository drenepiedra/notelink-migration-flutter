import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';

import '../core/share_content.dart';
import '../widgets/share_card.dart';

/// Lays out [ShareCard] off-screen, captures it as a PNG and opens the system
/// share sheet with the image file (not text).
Future<void> shareCardImage(
  BuildContext context, {
  required String appName,
  String? title,
  required List<ShareLineData> lines,
  required bool single,
  String? subject,
  String fileName = 'notelink.png',
  double pixelRatio = 3.0,
}) async {
  final overlay = Overlay.of(context, rootOverlay: true);
  final boundaryKey = GlobalKey();
  final entry = OverlayEntry(
    builder: (ctx) => Positioned(
      left: -2000,
      top: 0,
      child: IgnorePointer(
        child: RepaintBoundary(
          key: boundaryKey,
          child: Material(
            type: MaterialType.transparency,
            child: ShareCard(
              appName: appName,
              title: title,
              lines: lines,
              single: single,
            ),
          ),
        ),
      ),
    ),
  );
  overlay.insert(entry);
  try {
    WidgetsBinding.instance.scheduleFrame();
    await WidgetsBinding.instance.endOfFrame;
    await WidgetsBinding.instance.endOfFrame;

    final boundary = boundaryKey.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary) {
      throw StateError('Share card is not mounted');
    }
    final image = await boundary.toImage(pixelRatio: pixelRatio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final bytes = data?.buffer.asUint8List();
    if (bytes == null) {
      throw StateError('Could not encode share image');
    }
    final file = XFile.fromData(bytes, mimeType: 'image/png', name: fileName);
    await SharePlus.instance.share(
      ShareParams(
        files: [file],
        fileNameOverrides: [fileName],
        subject: subject,
      ),
    );
  } finally {
    entry.remove();
  }
}
