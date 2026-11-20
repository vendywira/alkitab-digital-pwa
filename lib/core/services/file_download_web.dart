import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Web: unduh lewat Blob URL, impor lewat `<input type="file">`.
Future<void> saveBytesFile(
  String name,
  Uint8List bytes, {
  String mime = 'application/octet-stream',
}) async {
  final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: mime));
  final url = web.URL.createObjectURL(blob);
  final anchor = web.HTMLAnchorElement()
    ..href = url
    ..download = name;
  // Harus menempel di dokumen agar klik dianggap unduhan; URL baru boleh
  // dicabut setelah unduhan mulai, kalau langsung dicabut unduhan batal.
  web.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  await Future<void>.delayed(const Duration(seconds: 1));
  web.URL.revokeObjectURL(url);
}

Future<Uint8List?> pickFileBytes({String accept = '.zip'}) async {
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = accept;
  final done = Completer<Uint8List?>();

  input.onChange.listen((_) async {
    final files = input.files;
    if (files == null || files.length == 0) {
      done.complete(null);
      return;
    }
    final file = files.item(0);
    if (file == null) {
      done.complete(null);
      return;
    }
    final buffer = await file.arrayBuffer().toDart;
    done.complete(buffer.toDart.asUint8List());
  });

  input.click();
  return done.future;
}
