import 'dart:typed_data';

class PickedLocalFile {
  final String name;
  final Uint8List bytes;
  final String? mimeType;

  const PickedLocalFile({
    required this.name,
    required this.bytes,
    this.mimeType,
  });
}
