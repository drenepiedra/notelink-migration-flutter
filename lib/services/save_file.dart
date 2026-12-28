import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';

import '../core/platform.dart';

/// Hands a generated file to the user: the share sheet on phones, a "Save
/// as" dialog on the computer. Returns false when the dialog was cancelled.
Future<bool> deliverFile(Uint8List bytes, {required String name, required String mimeType}) async {
  if (isDesktop) {
    final saved = await FilePicker.saveFile(fileName: name, bytes: bytes, mimeType: mimeType);
    return saved != null;
  }
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile.fromData(bytes, mimeType: mimeType, name: name)],
      fileNameOverrides: [name],
      subject: name,
      title: name,
    ),
  );
  return true;
}
