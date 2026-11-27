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
find build/web/canvaskit -name '*.symbols' -delete
python3 - <<'PY'
import re
path = 'build/web/flutter_service_worker.js'
src = open(path).read()
cleaned = re.sub(r'\s*"canvaskit/[^"]*\.symbols":\s*"[0-9a-f-]+",?', '', src)
open(path, 'w').write(cleaned)
PY
if grep -q '\.symbols' build/web/flutter_service_worker.js; then
  echo "entri .symbols masih ada di flutter_service_worker.js" >&2
  exit 1
fi

# LiteSpeed tidak mengompres application/wasm, jadi siapkan versi .br di sini
# dan biarkan web/.htaccess yang menyajikannya (canvaskit 7,0 MB → 2,2 MB).
command -v brotli >/dev/null || {
  echo "brotli tidak terpasang (brew install brotli)" >&2
  exit 1
}
find build/web -name '*.wasm' -print0 | while IFS= read -r -d '' f; do
  brotli -q 11 -f -o "$f.br" "$f"
done

rm -f "$OUT"
tar -czf "$OUT" -C build web
echo "API_BASE=${API_BASE}"
echo "artifact: ${OUT} ($(du -h "$OUT" | cut -f1))"
