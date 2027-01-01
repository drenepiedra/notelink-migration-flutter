import 'dart:math' as math;

import 'package:flutter/services.dart';

import '../core/sheet_parser.dart';

/// Android's on-device text reader, which also understands handwriting
/// (SheetReader.kt). Computers use [DesktopBridge.recognizeText].
class SheetReader {
  static const MethodChannel _channel = MethodChannel('notelink/sheet_reader');

  /// The pieces of text on the photo at [path]; empty when there is none.
  /// Throws a [PlatformException] when the photo could not be processed.
  static Future<List<TiltedLine>> read(String path) async {
    final raw = await _channel.invokeListMethod<Object?>('read', {'path': path});
    return [
      for (final item in (raw ?? const []).whereType<Map>())
        (
          text: item['text'] as String,
          corners: [
            for (final [x, y] in _pairs((item['corners'] as List).cast<double>())) math.Point<num>(x, y),
          ],
        ),
    ];
  }

  /// Frees the memory of the reader. It loads again on the next [read].
  static Future<void> close() async {
    try {
      await _channel.invokeMethod<void>('close');
    } on MissingPluginException {
      // Widget tests have no Android side.
    }
  }

  static Iterable<List<double>> _pairs(List<double> values) sync* {
    for (var i = 0; i + 1 < values.length; i += 2) {
      yield [values[i], values[i + 1]];
    }
  }
}
