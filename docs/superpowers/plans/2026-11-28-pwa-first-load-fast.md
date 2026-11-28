# PWA First Load Cepat — Rencana Implementasi

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Turunkan byte dan waktu tunggu sebelum layar unduh Alkitab muncul di iPhone dari ~12,6 MB / +2 s menjadi ~3,9 MB / 0 s.

**Architecture:** Tiga perubahan terpisah tanpa mengubah alur aplikasi: (1) kompresi transport untuk `application/wasm` + font di `.htaccess`; (2) lewati tunggu cek-versi 2 detik saat kunjungan pertama; (3) buang berkas `.symbols` dari build dan entri precache-nya. Semua bekerja di `alkitab-pwa/`.

**Tech Stack:** Flutter 3.35 (web, dart2js + CanvasKit), Apache/LiteSpeed `.htaccess`, service worker hasil `flutter build web`.

**Spec:** `alkitab-pwa/docs/superpowers/specs/2026-11-28-pwa-first-load-fast-design.md`

## Global Constraints

- Tidak menambah dependensi.
- Mekanisme update PWA (hash `flutter_service_worker.js` beda → `wipeCache()` + reload) harus tetap bekerja untuk kunjungan kedua dan seterusnya.
- Service worker harus tetap terinstal tanpa error setelah build dipangkas; precache tidak boleh menunjuk berkas yang tidak ada.
- Cache data Alkitab/catatan/media di IndexedDB tidak boleh tersentuh.
- Semua perintah dijalankan dari `alkitab-pwa/`.

## Review Focus

- `.htaccess` yang salah sintaks bisa membuat seluruh situs 500, bukan sekadar tanpa kompresi.
- Service worker yang menunjuk berkas hilang membuat cache offline mati tanpa pesan jelas.
- Kunjungan pertama yang tidak lagi menulis hash bisa membuat deteksi versi tidak pernah aktif lagi.
- Browser selain Safari (Chrome baru → `skwasm`, Chrome lama → `chromium`, Firefox → `skwasm_heavy`) tidak boleh ikut kehilangan varian yang dipakainya.
- Kompresi yang diterima server harus `br` atau `gzip`; kalau `content-encoding` kosong, perubahan 1 tidak menghasilkan apa pun.

---

### Task 1: Kompresi transport untuk wasm, font, dan teks

**Files:**
- Modify: `alkitab-pwa/web/.htaccess`

**Interfaces:**
- Consumes: tidak ada.
- Produces: header `Content-Encoding: br`/`gzip` untuk `/canvaskit/*.wasm`, `/sqlite3.wasm`, `*.ttf`, `*.js`, `*.css`.

- [ ] **Step 1: Tambahkan blok kompresi**

Sisipkan tepat setelah baris `AddType application/wasm .wasm`:

```apache
# Kompresi: wasm dan font tidak dikompres LiteSpeed secara default.
<IfModule mod_brotli.c>
  AddOutputFilterByType BROTLI_COMPRESS application/wasm text/javascript \
    text/css application/json image/svg+xml font/ttf font/otf
</IfModule>
<IfModule mod_deflate.c>
  AddOutputFilterByType DEFLATE application/wasm text/javascript text/css \
    application/json image/svg+xml font/ttf font/otf
</IfModule>
```

- [ ] **Step 2: Cek sintaks dan isi**

Run:
```bash
grep -c "BROTLI_COMPRESS application/wasm" web/.htaccess
grep -c "DEFLATE application/wasm" web/.htaccess
grep -n "^AddType application/wasm .wasm" web/.htaccess
```
Expected: `1`, `1`, dan blok `IfModule` berada setelah baris `AddType`.

- [ ] **Step 3: Commit**

```bash
git add web/.htaccess
git commit -m "perf(web): aktifkan brotli/deflate untuk wasm dan font"
```

- [ ] **Step 4: Verifikasi setelah upload (bukan lokal)**

Setelah isi `web/` diunggah ke cPanel:
```bash
curl -sI -H "Accept-Encoding: br, gzip" https://alkitabdigital.my.id/canvaskit/canvaskit.wasm | grep -i content-encoding
curl -sI -H "Accept-Encoding: br, gzip" https://alkitabdigital.my.id/sqlite3.wasm | grep -i content-encoding
curl -sI -H "Accept-Encoding: br, gzip" https://alkitabdigital.my.id/main.dart.js | grep -i content-encoding
```
Expected: tiga baris `content-encoding`. Kalau wasm kosong, LiteSpeed menolak kompresi → laporkan, jangan lanjut ke Opsi B tanpa persetujuan.

---

### Task 2: Jangan tahan start Flutter saat kunjungan pertama

**Files:**
- Modify: `alkitab-pwa/web/index.html` (blok `// Cek versi sebelum memuat Flutter…`)

**Interfaces:**
- Consumes: fungsi yang sudah ada di skrip yang sama — `readHash()`, `writeHash(value)`, `checkVersion()`, `startApp()`, `timeout`.
- Produces: `startApp()` dipanggil segera bila `readHash()` kosong; hash tetap ditulis lewat `checkVersion()`.

- [ ] **Step 1: Ganti blok start**

Ganti:

```js
      var timeout = new Promise(function (resolve) {
        setTimeout(resolve, 2000);
      });
      Promise.race([checkVersion(), timeout]).then(startApp, startApp);
```

dengan:

```js
      var timeout = new Promise(function (resolve) {
        setTimeout(resolve, 2000);
      });
      // Kunjungan pertama: belum ada cache yang perlu dibatalkan, jadi jangan
      // tunggu jaringan. checkVersion() tetap jalan untuk menyimpan hash.
      if (!readHash()) {
        startApp();
        checkVersion();
      } else {
        Promise.race([checkVersion(), timeout]).then(startApp, startApp);
      }
```

- [ ] **Step 2: Buktikan urutan permintaan saat kunjungan pertama**

Tanpa `localStorage` (profil Chrome baru), `flutter_bootstrap.js` harus diminta
hampir bersamaan dengan `index.html`, bukan 2 detik kemudian.

Run:
```bash
cd web && rm -f /tmp/srv.log && (python3 -m http.server 8877 >/tmp/srv.log 2>&1 &) && sleep 1 \
 && echo '<script>window.__ok=1</script>' > flutter_bootstrap.js \
 && "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new --disable-gpu \
    --user-data-dir=/tmp/chrome-first-visit --virtual-time-budget=4000 \
    --dump-dom http://127.0.0.1:8877/index.html >/dev/null 2>&1; \
 pkill -f "http.server 8877"; grep -E "index.html|flutter_bootstrap.js|flutter_service_worker.js" /tmp/srv.log
```
Expected: `flutter_bootstrap.js` muncul dan **tidak** didahului jeda 2 detik; urutannya `index.html`, lalu `flutter_bootstrap.js` dan `flutter_service_worker.js` berdekatan.

- [ ] **Step 3: Buktikan kunjungan kedua (hash sudah tersimpan) tetap memuat**

Origin dan profil harus sama dengan Step 2, jadi pakai port `8877` lagi:

```bash
cd web && rm -f /tmp/srv2.log && (python3 -m http.server 8877 >/tmp/srv2.log 2>&1 &) && sleep 1 \
 && "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new --disable-gpu \
    --user-data-dir=/tmp/chrome-first-visit --virtual-time-budget=4000 \
    --dump-dom http://127.0.0.1:8877/index.html >/dev/null 2>&1; \
 pkill -f "http.server 8877"; grep -c "flutter_bootstrap.js" /tmp/srv2.log
```
Expected: `1` — jalur lama tetap memuat aplikasi (tidak hang menunggu cek versi).

- [ ] **Step 4: Bersihkan stub dan commit**

```bash
cd .. && rm -f web/flutter_bootstrap.js && git status --porcelain web/
git add web/index.html
git commit -m "perf(web): mulai Flutter segera pada kunjungan pertama"
```
Expected: `git status` tidak menampilkan `web/flutter_bootstrap.js`.

---

### Task 3: Buang berkas `.symbols` dan entri precache-nya

**Files:**
- Modify: `alkitab-pwa/release_web.sh` (setelah `flutter build web`, sebelum `tar`)

**Interfaces:**
- Consumes: hasil `flutter build web` di `build/web`.
- Produces: `build/web` tanpa `canvaskit/*.symbols`; `flutter_service_worker.js` tanpa entri `symbols`; `RESOURCES` hanya menunjuk berkas yang ada.

- [ ] **Step 1: Tambahkan langkah pemangkasan**

Sisipkan setelah blok pemeriksaan `for f in main.dart.wasm main.dart.js flutter_bootstrap.js`:

```bash
# Peta simbol debug tidak dipakai runtime. Hapus berkasnya DAN entri
# precache-nya; service worker gagal instal kalau menunjuk berkas 404.
rm -f build/web/canvaskit/*.symbols
python3 - <<'PY'
import re
path = 'build/web/flutter_service_worker.js'
src = open(path).read()
cleaned = re.sub(r'\s*"canvaskit/[^"]*\.symbols":\s*"[0-9a-f-]+",?', '', src)
open(path, 'w').write(cleaned)
PY
```

- [ ] **Step 2: Bangun dan verifikasi hasilnya**

Run:
```bash
ls build/web/canvaskit/*.symbols 2>/dev/null | wc -l
grep -c "symbols" build/web/flutter_service_worker.js
```
Expected: `0`, `0`.

- [ ] **Step 3: Buktikan precache tidak menunjuk berkas hilang**

Run:
```bash
cd build/web && python3 - <<'PY'
import re, os
s = open('flutter_service_worker.js').read()
body = re.search(r'RESOURCES\s*=\s*\{(.*?)\}', s, re.S).group(1)
keys = re.findall(r'"([^"]+)"\s*:', body)
missing = [k for k in keys if not os.path.exists(k)]
print(len(keys), 'entri,', len(missing), 'hilang', missing[:5])
PY
```
Expected: `0 hilang`.

- [ ] **Step 4: Commit**

```bash
cd ../.. && git add release_web.sh
git commit -m "perf(release): buang peta simbol canvaskit dari build"
```

---

### Task 4: Rilis dan ukur

**Files:**
- Modify: tidak ada.

**Interfaces:**
- Consumes: Task 1–3.
- Produces: `build/alkitab-pwa-web.tar.gz` baru + angka sebelum/sesudah.

- [ ] **Step 1: Jalankan analyze dan test**

Run: `flutter analyze 2>&1 | tail -3` dan `flutter test 2>&1 | tail -2`
Expected: analyze tanpa `error`/`warning` (info lama boleh), test `All tests passed!`.

- [ ] **Step 2: Build rilis**

Run: `./release_web.sh 2>&1 | tail -3`
Expected: `artifact: build/alkitab-pwa-web.tar.gz` dengan ukuran lebih kecil dari 14M.

- [ ] **Step 3: Catat angka akhir**

Run:
```bash
du -sh build/web && du -h build/alkitab-pwa-web.tar.gz \
 && du -k build/web/canvaskit/canvaskit.wasm build/web/sqlite3.wasm \
 && grep -c "boot-splash" build/web/index.html
```
Expected: direktori lebih kecil dari 39M, tar < 14M, `boot-splash` = 4 (splash masih ada).

- [ ] **Step 4: Lapor ke pengguna**

Sampaikan: ukuran tar, byte yang diunduh iPhone sebelum layar unduh (perkiraan dari ukuran berkas), dan ingatkan Task 1 Step 4 (curl header) setelah upload — kompresi hanya terbukti di server.
