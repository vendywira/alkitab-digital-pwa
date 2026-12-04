import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Memanggil helper di `web/index.html` (Media Session API).
@JS('alkitabMediaSession')
external void _alkitabMediaSession(JSAny? options);

void Function(String action)? _handler;
bool _listening = false;

void setMediaSession({String? title, String? artist, String? state}) {
  _alkitabMediaSession({
    if (title != null) 'title': title,
    if (artist != null) 'artist': artist,
    if (state != null) 'playbackState': state,
  }.jsify());
}

/// Aksi tombol media dari layar kunci/headset diteruskan lewat CustomEvent.
void setMediaActionHandler(void Function(String action) handler) {
  _handler = handler;
  if (_listening) return;
  _listening = true;
  web.window.addEventListener(
    'alkitab-media-action',
    ((web.Event event) {
      final detail = (event as web.CustomEvent).detail;
      if (detail is JSString) _handler?.call(detail.toDart);
    }).toJS,
  );
}
