import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/version.dart';

/// A newer version published on the NoteLink page.
class AppUpdate {
  final String version;

  /// What is new, by language ('es', 'en').
  final Map<String, String> notes;

  /// Installer for this computer.
  final Uri file;
  final int size;
  final String sha256;

  const AppUpdate({
    required this.version,
    required this.notes,
    required this.file,
    required this.size,
    required this.sha256,
  });
}

/// Looks for new versions of the Windows and Mac apps. The page publishes the
/// three systems together and describes them in one file, version.json (see
/// scripts/release.mjs in notelink-landing). Nothing about the user is sent.
class UpdateService {
  static final Uri feed = Uri.parse('https://drenepiedra.github.io/notelink-landing/version.json');

  /// "Later" hides the notice of that version for this long.
  static const Duration snooze = Duration(days: 3);
  static const String _laterKey = 'notelink_update_later';

  static bool isNewer(String candidate, String current) {
    List<int> parts(String v) => [for (final part in v.split('.')) int.tryParse(part) ?? 0];
    final a = parts(candidate);
    final b = parts(current);
    for (var i = 0; i < a.length || i < b.length; i++) {
      final x = i < a.length ? a[i] : 0;
      final y = i < b.length ? b[i] : 0;
      if (x != y) return x > y;
    }
    return false;
  }

  /// The published version when it is newer than this one, or null. Throws
  /// when the page cannot be read.
  static Future<AppUpdate?> check({http.Client? client, Uri? feed, String? system, String current = appVersion}) async {
    final source = feed ?? UpdateService.feed;
    final http.Response response;
    final own = client ?? http.Client();
    try {
      response = await own.get(source).timeout(const Duration(seconds: 15));
    } finally {
      if (client == null) own.close();
    }
    if (response.statusCode != 200) throw HttpException('${response.statusCode}', uri: source);
    final data = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    final version = data['version'] as String;
    if (!isNewer(version, current)) return null;
    final files = data['files'] as Map<String, dynamic>;
    final file = files[system ?? (Platform.isMacOS ? 'mac' : 'windows')] as Map<String, dynamic>;
    final uri = source.resolve(file['path'] as String);
    // Installers only ever come from the page itself.
    if (uri.origin != source.origin) throw const FormatException('Installer outside the page');
    return AppUpdate(
      version: version,
      notes: Map<String, String>.from(data['notes'] as Map),
      file: uri,
      size: file['size'] as int,
      sha256: file['sha256'] as String,
    );
  }

  static Future<bool> isSnoozed(AppUpdate update, {DateTime? now}) async {
    final saved = (await SharedPreferences.getInstance()).getString(_laterKey)?.split('|');
    if (saved == null || saved.length != 2 || saved.first != update.version) return false;
    final since = DateTime.fromMillisecondsSinceEpoch(int.tryParse(saved.last) ?? 0);
    return (now ?? DateTime.now()).difference(since) < snooze;
  }

  static Future<void> remindLater(AppUpdate update) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_laterKey, '${update.version}|${DateTime.now().millisecondsSinceEpoch}');
  }

  /// Downloads the installer and checks that it arrived whole. Returns null
  /// when [cancelled] turns true on the way.
  static Future<File?> download(
    AppUpdate update, {
    http.Client? client,
    void Function(double progress)? onProgress,
    bool Function()? cancelled,
  }) async {
    final own = client ?? http.Client();
    final folder = await Directory.systemTemp.createTemp('notelink_update');
    var done = false;
    try {
      final file = File('${folder.path}${Platform.pathSeparator}NoteLink-${update.version}.exe');
      final response = await own.send(http.Request('GET', update.file)).timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) throw HttpException('${response.statusCode}', uri: update.file);
      final sink = file.openWrite();
      var received = 0;
      try {
        await for (final chunk in response.stream.timeout(const Duration(seconds: 30))) {
          if (cancelled?.call() ?? false) return null;
          sink.add(chunk);
          received += chunk.length;
          onProgress?.call((received / update.size).clamp(0, 1).toDouble());
        }
      } finally {
        await sink.close();
      }
      final digest = await sha256.bind(file.openRead()).first;
      if (digest.toString() != update.sha256) throw const FormatException('Incomplete download');
      done = true;
      return file;
    } finally {
      if (client == null) own.close();
      if (!done) await folder.delete(recursive: true);
    }
  }

  /// Runs the Windows installer and closes the app, which the installer opens
  /// again when it finishes (see windows/installer/notelink.iss).
  static Future<Never> install(File installer, {required Future<void> Function() beforeExit}) async {
    await beforeExit();
    await Process.start(
      installer.path,
      const ['/SILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/RELAUNCH=1'],
      mode: ProcessStartMode.detached,
    );
    exit(0);
  }
}
