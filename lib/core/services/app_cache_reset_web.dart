import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Hapus semua Cache Storage + lepas service worker, lalu reload.
///
/// Dipakai saat boot gagal karena state aplikasi lama (mis. DB dari build
/// sebelumnya): muat ulang memaksa aset baru diambil dari jaringan.
/// Mengembalikan `false` kalau offline — menghapus cache saat offline membuat
/// aplikasi tidak bisa dimuat sama sekali.
Future<bool> reloadFreshApp() async {
  if (!web.window.navigator.onLine) return false;
  try {
    final caches = web.window.caches;
    final keys = (await caches.keys().toDart).toDart;
    for (final key in keys) {
      await caches.delete(key.toDart).toDart;
    }
  } catch (_) {
    // Cache Storage bisa tidak tersedia (mode privat): lanjut reload saja.
  }
  try {
    final registrations = await web.window.navigator.serviceWorker
        .getRegistrations()
        .toDart;
    for (final registration in registrations.toDart) {
      await registration.unregister().toDart;
    }
  } catch (_) {}
  web.window.location.reload();
  return true;
}
