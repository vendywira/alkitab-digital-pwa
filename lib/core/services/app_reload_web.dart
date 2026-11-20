import 'package:web/web.dart' as web;

/// Muat ulang halaman web supaya paket terjemahan baru dipakai bootstrap.
bool reloadApp() {
  web.window.location.reload();
  return true;
}
