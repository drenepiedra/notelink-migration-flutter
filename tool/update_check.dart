// Checks, on a real Windows, that the app can update itself: it serves the
// installer in the NOTELINK_SETUP variable as if it were a newer version, then
// downloads it and hands over to it. The "Desktop" workflow builds and runs it:
//   flutter build windows -t tool/update_check.dart
// On success it closes with the installer running; if not, it says why in
// %TEMP%\notelink_update_check.txt.
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:notelink/services/updates.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SizedBox.shrink());
  try {
    final setup = await File(Platform.environment['NOTELINK_SETUP']!).readAsBytes();
    final page = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    page.listen((request) {
      if (request.uri.path == '/version.json') {
        request.response.write(jsonEncode({
          'version': '99.0.0',
          'notes': {'es': '', 'en': ''},
          'files': {
            'windows': {'path': 'setup.exe', 'size': setup.length, 'sha256': '${sha256.convert(setup)}'},
          },
        }));
      } else {
        request.response.add(setup);
      }
      request.response.close();
    });
    final update = await UpdateService.check(feed: Uri.parse('http://127.0.0.1:${page.port}/version.json'));
    final file = await UpdateService.download(update!);
    await UpdateService.install(file!, beforeExit: () async {});
  } catch (e) {
    File('${Directory.systemTemp.path}${Platform.pathSeparator}notelink_update_check.txt').writeAsStringSync('$e');
    exit(1);
  }
}
