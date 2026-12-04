import 'dart:js_interop';

/// Memanggil helper di `web/index.html` (Screen Wake Lock API).
@JS('alkitabWakeLock')
external void _alkitabWakeLock(bool on);

void setWakeLock(bool on) => _alkitabWakeLock(on);
