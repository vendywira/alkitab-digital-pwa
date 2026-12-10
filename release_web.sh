#!/usr/bin/env bash
# Build PWA produksi (Wasm + fallback JS), bungkus untuk upload manual cPanel.
# ponytail: tidak ada langkah upload; tambah rsync kalau deploy manual mulai menyakitkan.
set -euo pipefail

cd "$(dirname "$0")"

# Naikkan versi patch setiap rilis web, atau pakai versi manual dari argumen.
if [[ $# -gt 0 ]]; then
  ./scripts/bump_version.sh "$1"
else
  ./scripts/bump_version.sh
fi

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

# SW bawaan hanya mem-precache `index.html`, bukan start URL `/`. PWA yang
# dibuka offline sebelum pernah dibuka ulang saat online lalu tidak punya entri
# `/` → onlineFirst gagal → browser menampilkan halaman offline. Precahce `/`
# dan sediakan fallback index.html untuk navigasi (mis. start_url ber-query).
python3 - <<'PY'
path = 'build/web/flutter_service_worker.js'
src = open(path).read()

core_anchor = 'const CORE = ["main.dart.js",'
assert core_anchor in src, 'anchor CORE tidak ditemukan'
src = src.replace(core_anchor, 'const CORE = ["/", "main.dart.js",', 1)

fallback_anchor = (
    "    }).catch((error) => {\n"
    "      return caches.open(CACHE_NAME).then((cache) => {\n"
    "        return cache.match(event.request).then((response) => {\n"
    "          if (response != null) {\n"
    "            return response;\n"
    "          }\n"
    "          throw error;\n"
    "        });\n"
    "      });\n"
    "    })")
assert fallback_anchor in src, 'anchor onlineFirst tidak ditemukan'
src = src.replace(fallback_anchor, (
    "    }).catch(async (error) => {\n"
    "      const cache = await caches.open(CACHE_NAME);\n"
    "      const cached = await cache.match(event.request);\n"
    "      if (cached != null) return cached;\n"
    "      if (event.request.mode === 'navigate') {\n"
    "        const shell = await cache.match('index.html');\n"
    "        if (shell != null) return shell;\n"
    "      }\n"
    "      throw error;\n"
    "    })"), 1)

open(path, 'w').write(src)
PY
grep -q 'const CORE = \["/", "main.dart.js"' build/web/flutter_service_worker.js || {
  echo "precache start URL gagal" >&2
  exit 1
}
grep -q "event.request.mode === 'navigate'" build/web/flutter_service_worker.js || {
  echo "fallback navigasi onlineFirst gagal" >&2
  exit 1
}

# sqlite3.wasm & drift_worker.js lewat network-first. Cache-first membuat satu
# salinan buruk menempel selamanya — drift lalu gagal `fetch` dan app menampilkan
# "Periksa koneksi" walau server sehat. Online selalu ambil jaringan (salinan
# cache ikut ditimpa), offline tetap dari cache.
python3 - <<'PY'
path = 'build/web/flutter_service_worker.js'
src = open(path).read()

anchor = ("  // If the URL is the index.html, perform an online-first request.\n"
          "  if (key == '/') {\n"
          "    return onlineFirst(event);\n"
          "  }")
assert anchor in src, 'anchor fetch handler tidak ditemukan'
src = src.replace(anchor, (
    "  if (key == 'sqlite3.wasm' || key == 'drift_worker.js' ||\n"
    "      key == 'main.dart.js' || key == 'main.dart.mjs' ||\n"
    "      key == 'main.dart.wasm') {\n"
    "    return networkFirst(event);\n"
    "  }\n" + anchor), 1)

fn_anchor = ("// Attempt to download the resource online before falling back to\n"
             "// the offline cache.\n"
             "function onlineFirst(event) {")
assert fn_anchor in src, 'anchor onlineFirst tidak ditemukan'
src = src.replace(fn_anchor, (
    "// Network-first untuk berkas database: salinan cache yang buruk tidak\n"
    "// bisa menempel. Offline tetap memakai cache. Kalau jaringan lebih lambat\n"
    "// dari 2 detik, cache langsung dipakai dan unduhan lanjut di latar.\n"
    "function networkFirst(event) {\n"
    "  return event.respondWith((async () => {\n"
    "    const cache = await caches.open(CACHE_NAME);\n"
    "    const cached = await cache.match(event.request);\n"
    "    const network = fetch(event.request).then((response) => {\n"
    "      if (response && Boolean(response.ok)) {\n"
    "        cache.put(event.request, response.clone()).catch(() => {});\n"
    "      }\n"
    "      return response;\n"
    "    });\n"
    "    if (cached) {\n"
    "      let timer;\n"
    "      const slow = new Promise((resolve) => {\n"
    "        timer = setTimeout(() => resolve(null), 2000);\n"
    "      });\n"
    "      try {\n"
    "        const first = await Promise.race([network, slow]);\n"
    "        if (first) return first;\n"
    "        network.catch(() => {});\n"
    "        return cached;\n"
    "      } catch (_) {\n"
    "        // Jaringan gagal (offline/fetch error): pakai cache.\n"
    "        return cached;\n"
    "      } finally {\n"
    "        clearTimeout(timer);\n"
    "      }\n"
    "    }\n"
    "    try {\n"
    "      return await network;\n"
    "    } catch (error) {\n"
    "      const fallback = await cache.match(event.request);\n"
    "      if (fallback != null) return fallback;\n"
    "      throw error;\n"
    "    }\n"
    "  })());\n"
    "}\n" + fn_anchor), 1)

open(path, 'w').write(src)
PY
grep -q 'function networkFirst' build/web/flutter_service_worker.js || {
  echo "patch networkFirst gagal" >&2
  exit 1
}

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
