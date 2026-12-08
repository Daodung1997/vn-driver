import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import 'picked_local_file.dart';

Future<PickedLocalFile?> pickPlatformLocalFile({
  bool imagesOnly = false,
}) async {
  final picked = await FilePicker.platform.pickFiles(
    type: imagesOnly ? FileType.image : FileType.any,
    withData: true,
  );
  if (picked == null || picked.files.isEmpty) return null;
  final pf = picked.files.first;
  Uint8List? bytes = pf.bytes;
  if ((bytes == null || bytes.isEmpty) &&
      pf.path != null &&
      pf.path!.isNotEmpty) {
    bytes = await File(pf.path!).readAsBytes();
  }
  if (bytes == null || bytes.isEmpty) return null;
  return PickedLocalFile(
    name: pf.name.isNotEmpty ? pf.name : 'upload.bin',
    bytes: bytes,
  );
}
