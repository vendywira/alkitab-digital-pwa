import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

enum PwaPlatform { android, ios, desktop }

/// Platform dari user agent. iPadOS modern melaporkan "Macintosh" tetapi
/// punya lebih dari satu titik sentuh.
PwaPlatform get pwaPlatform {
  final ua = web.window.navigator.userAgent.toLowerCase();
  final iPadOs =
      ua.contains('macintosh') && web.window.navigator.maxTouchPoints > 1;
  if (ua.contains('iphone') ||
      ua.contains('ipad') ||
      ua.contains('ipod') ||
      iPadOs) {
    return PwaPlatform.ios;
  }
  if (ua.contains('android')) return PwaPlatform.android;
  return PwaPlatform.desktop;
}

/// `true` bila aplikasi berjalan sebagai PWA terpasang.
final ValueNotifier<bool> pwaInstalled = ValueNotifier<bool>(false);

bool _isStandalone() {
  if (web.window.matchMedia('(display-mode: standalone)').matches) return true;
  final iosStandalone = web.window.navigator
      .getProperty('standalone'.toJS)
      ?.dartify();
  return iosStandalone == true;
}

/// Event `beforeinstallprompt` disimpan agar bisa dipicu dari tombol.
JSObject? _promptEvent;

bool get canInstall => _promptEvent != null;

void initPwaInstall() {
  pwaInstalled.value = _isStandalone();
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
      pwaInstalled.value = true;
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
