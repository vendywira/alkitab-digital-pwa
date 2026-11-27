#!/usr/bin/env bash
# Build PWA produksi (Wasm + fallback JS), bungkus untuk upload manual cPanel.
# ponytail: tidak ada langkah upload; tambah rsync kalau deploy manual mulai menyakitkan.
set -euo pipefail

cd "$(dirname "$0")"

API_BASE="${API_BASE:-https://api.alkitabdigital.my.id}"
OUT="build/alkitab-pwa-web.tar.gz"

flutter clean
flutter pub get
flutter build web \
  --release \
  --wasm \
  --no-web-resources-cdn \
  --pwa-strategy=offline-first \
  --dart-define="API_BASE=${API_BASE}"

for f in main.dart.wasm main.dart.js flutter_bootstrap.js; do
  [ -f "build/web/$f" ] || { echo "build/web/$f tidak ada" >&2; exit 1; }
done

# Peta simbol debug tidak dipakai runtime (~5 MB). Hapus berkasnya DAN entri
# precache-nya: service worker gagal instal kalau menunjuk berkas yang 404.
rm -f build/web/canvaskit/*.symbols
python3 - <<'PY'
import re
path = 'build/web/flutter_service_worker.js'
src = open(path).read()
cleaned = re.sub(r'\s*"canvaskit/[^"]*\.symbols":\s*"[0-9a-f-]+",?', '', src)
open(path, 'w').write(cleaned)
PY

rm -f "$OUT"
tar -czf "$OUT" -C build web
echo "API_BASE=${API_BASE}"
echo "artifact: ${OUT} ($(du -h "$OUT" | cut -f1))"
