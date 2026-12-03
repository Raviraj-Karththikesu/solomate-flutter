import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Opens a received PDF in a new browser tab from memory (a blob URL).
Future<bool> openPdf(String name, Uint8List bytes) async {
  final blob = web.Blob(
    [bytes.toJS].toJS,
    web.BlobPropertyBag(type: 'application/pdf'),
  );
  final url = web.URL.createObjectURL(blob);
  web.window.open(url, '_blank');
  Future<void>.delayed(
    const Duration(minutes: 2),
    () => web.URL.revokeObjectURL(url),
  );

  return true;
}
