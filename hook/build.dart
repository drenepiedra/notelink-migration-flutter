import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';

/// Puts the dictation library in the Windows and Mac apps, if
/// native/tinyasr/build_desktop.sh left it ready. Without it (and on phones,
/// which carry their own) the app builds the same and has no offline dictation.
void main(List<String> args) async {
  await build(args, (input, output) async {
    if (!input.config.buildCodeAssets) return;
    final os = input.config.code.targetOS;
    final extension = switch (os) {
      OS.windows => 'dll',
      OS.macOS => 'dylib',
      OS.linux => 'so', // only for the tests
      _ => null,
    };
    if (extension == null) return;
    final file = input.packageRoot
        .resolve('native/tinyasr/prebuilt/$os-${input.config.code.targetArchitecture}.$extension');
    output.dependencies.add(file);
    if (!await _exists(file)) return;
    output.assets.code.add(CodeAsset(
      package: input.packageName,
      name: 'services/tinyasr_library.dart',
      linkMode: DynamicLoadingBundled(),
      file: file,
    ));
  });
}

Future<bool> _exists(Uri file) => File.fromUri(file).exists();
