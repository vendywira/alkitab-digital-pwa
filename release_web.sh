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

rm -f "$OUT"
tar -czf "$OUT" -C build web
echo "API_BASE=${API_BASE}"
echo "artifact: ${OUT} ($(du -h "$OUT" | cut -f1))"
