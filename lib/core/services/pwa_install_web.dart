import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

/// Event `beforeinstallprompt` disimpan agar bisa dipicu dari tombol.
JSObject? _promptEvent;

bool get canInstall => _promptEvent != null;

void initPwaInstall() {
  web.window.addEventListener(
    'beforeinstallprompt',
    ((web.Event event) {
      // Tahan banner otomatis; instalasi hanya lewat tombol kita.
      event.preventDefault();
      _promptEvent = event as JSObject;
    }).toJS,
  );
  web.window.addEventListener(
    'appinstalled',
    ((web.Event _) {
      _promptEvent = null;
    }).toJS,
  );
}

/// Tampilkan dialog instalasi bawaan browser.
///
/// `false` berarti browser tidak menyediakan prompt (mis. iOS Safari, sudah
/// terpasang, atau kebijakan browser) — tampilkan panduan manual.
Future<bool> promptInstall() async {
  final event = _promptEvent;
  if (event == null) return false;
  _promptEvent = null;
  try {
    final result = event.callMethod('prompt'.toJS);
    if (result != null) {
      await (result as JSPromise<JSAny?>).toDart;
    }
    return true;
  } catch (_) {
    return false;
  }
}
