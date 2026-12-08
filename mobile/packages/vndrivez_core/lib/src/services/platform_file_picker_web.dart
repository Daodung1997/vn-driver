import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'picked_local_file.dart';

/// Direct HTML5 `<input type="file">` picker for Flutter Web.
/// Avoids `FilePicker.platform` plugin-registrant `LateInitializationError` and keeps
/// the input element attached to DOM until selection finishes so `change` fires reliably across all browsers.
Future<PickedLocalFile?> pickPlatformLocalFile({
  bool imagesOnly = false,
}) async {
  final completer = Completer<PickedLocalFile?>();
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..multiple = false
    ..accept = imagesOnly ? 'image/*' : '';

  input.style
    ..position = 'fixed'
    ..left = '-9999px'
    ..top = '-9999px'
    ..opacity = '0';

  bool settled = false;
  JSFunction? focusHandlerJs;

  void cleanup() {
    if (focusHandlerJs != null) {
      web.window.removeEventListener('focus', focusHandlerJs);
      focusHandlerJs = null;
    }
    try {
      input.remove();
    } catch (_) {}
  }

  void finish(PickedLocalFile? result) {
    if (settled) return;
    settled = true;
    cleanup();
    if (!completer.isCompleted) {
      completer.complete(result);
    }
  }

  void handleChange(web.Event _) {
    final files = input.files;
    if (files == null || files.length == 0) {
      finish(null);
      return;
    }
    final file = files.item(0);
    if (file == null) {
      finish(null);
      return;
    }

    final reader = web.FileReader();
    reader.onLoadEnd.listen((_) {
      if (reader.error != null) {
        finish(null);
        return;
      }
      final res = reader.result;
      if (res != null && res.isA<JSArrayBuffer>()) {
        final bytes = (res as JSArrayBuffer).toDart.asUint8List();
        final mime = file.type.trim().isNotEmpty ? file.type.trim() : null;
        final name = file.name.trim().isNotEmpty ? file.name.trim() : 'upload.png';
        finish(PickedLocalFile(name: name, bytes: bytes, mimeType: mime));
      } else {
        finish(null);
      }
    });
    reader.readAsArrayBuffer(file);
  }

  void handleCancel(web.Event _) {
    finish(null);
  }

  void handleWindowFocus(web.Event _) {
    Future<void>.delayed(const Duration(milliseconds: 1200), () {
      if (!settled && (input.files == null || input.files!.length == 0)) {
        finish(null);
      }
    });
  }

  focusHandlerJs = handleWindowFocus.toJS;
  input.addEventListener('change', handleChange.toJS);
  input.addEventListener('cancel', handleCancel.toJS);
  web.window.addEventListener('focus', focusHandlerJs);

  web.document.body?.append(input);
  input.click();

  return completer.future;
}
