# PWA: first load lebih cepat (Opsi A)

Tanggal: 2026-11-28
Status: menunggu persetujuan

## Kenapa

Di iPhone, layar unduh Alkitab baru muncul setelah ~12,6 MB terunduh. Rendering
Flutter butuh engine; Safari tidak bisa memakai Wasm (loader mengunci
`webkit:!1`), jadi selalu jalur `dart2js + CanvasKit`. CanvasKit versi full
6,9 MB dan dikirim tanpa kompresi karena LiteSpeed tidak mengompres
`application/wasm`.

Tujuan: layar unduh muncul jauh lebih cepat, byte lebih kecil, alur aplikasi
tidak berubah.

## Angka sekarang (Safari/iOS)

| Berkas | Di server | Di kabel |
|---|---|---|
| `canvaskit/canvaskit.wasm` | 6,9 MB | 6,9 MB (tanpa kompresi) |
| `main.dart.js` | 3,7 MB | 1,09 MB (br) |
| `sqlite3.wasm` | 714 KB | 714 KB (tanpa kompresi) |
| Inter 400/500/600/700 | 1,3 MB | ~570 KB (br) |
| `index.html` | 9,2 KB | 9,2 KB |
| **Total** | | **~12,6 MB** |

Tambahan: `index.html` menahan `startApp()` sampai 2 detik menunggu cek hash
versi; `flutter_service_worker.js` mem-precache 51 entri / ~39 MB termasuk
5 MB berkas `.symbols` yang tidak pernah dipakai saat runtime.

## Opsi yang dipertimbangkan

- **A. Pangkas transport di sisi kita** — kompresi wasm di server, buang
  tunggu 2 detik, buang `.symbols`. Tidak ada dependensi baru. **Dipilih.**
- **B. CanvasKit dari gstatic** — satu baris (`--no-web-resources-cdn`
  dihapus), canvaskit jadi 1,62 MB karena Google sudah brotli. Ditolak:
  bergantung CDN pihak ketiga, di luar kontrol, dan hasil akhirnya sama
  dengan A kalau server kita mengompres.
- **C. A + B** — B tidak berguna kalau A berhasil.

## Desain

### 1. Kompresi di server — `web/.htaccess`

Tambahkan, dibungkus `IfModule` supaya tidak error bila modul tidak ada:

```apache
<IfModule mod_brotli.c>
  AddOutputFilterByType BROTLI_COMPRESS application/wasm text/javascript \
    text/css application/json image/svg+xml font/ttf font/otf
</IfModule>
<IfModule mod_deflate.c>
  AddOutputFilterByType DEFLATE application/wasm text/javascript text/css \
    application/json image/svg+xml font/ttf font/otf
</IfModule>
```

Perkiraan: canvaskit 6,9 → ~1,9 MB, sqlite3 714 → ~280 KB.

### 2. Jangan tunggu 2 detik pada kunjungan pertama — `web/index.html`

Belum ada hash tersimpan = belum ada cache yang perlu dibatalkan, jadi tidak
ada yang perlu ditunggu:

```js
if (!readHash()) {
  startApp();
  checkVersion();            // tulis hash untuk perbandingan berikutnya
} else {
  Promise.race([checkVersion(), timeout]).then(startApp, startApp);
}
```

Mekanisme update (hash beda → `wipeCache()` + reload) tetap utuh untuk
kunjungan berikutnya. Hemat hingga 2 detik.

### 3. Buang berkas debug — `release_web.sh`

Setelah `flutter build web`, sebelum `tar`:
- hapus `build/web/canvaskit/*.symbols` (4 berkas, ~5 MB);
- hapus entri `"canvaskit/...symbols"` yang sesuai dari `RESOURCES` di
  `flutter_service_worker.js` (kalau tidak dihapus, instalasi service worker
  gagal karena 404 lalu cache offline mati).

Varian `canvaskit`, `chromium`, `skwasm`, `skwasm_heavy` tetap semua: masing-
masing dipakai browser berbeda (Safari, Chrome lama, Chrome baru, Firefox).

### 4. Tidak dikerjakan

- **Preload `canvaskit.wasm`** — spekulatif, dan kalau atribut preload tidak
  persis sama dengan request Flutter, berkas terunduh dua kali (6,9 MB
  terbuang). Tidak sepadan.
- **Pangkas font Inter (italic)** — hanya ~300 KB mentah, sudah terkompresi.
- **Ubah daftar precache service worker lebih jauh** — bergantung pada
  template Flutter; menyunting lebih banyak berisiko cache offline rusak.

## Hasil yang diharapkan

| | Sekarang | Sesudah |
|---|---|---|
| Byte sebelum layar unduh (iOS) | ~12,6 MB | ~3,9 MB |
| Tunggu cek versi kunjungan pertama | 0–2 s | 0 s |
| Precache service worker | ~39 MB | ~34 MB |
| Alur aplikasi | | tidak berubah |

## Verifikasi

1. `flutter analyze` (tetap 0 error) + `flutter test` (semua lulus).
2. `./release_web.sh` → pastikan tidak ada `canvaskit/*.symbols` di
   `build/web`, `grep -c symbols flutter_service_worker.js` = 0, ukuran tar
   turun.
3. Setelah upload, dari mesin ini:
   ```bash
   curl -sI -H "Accept-Encoding: br, gzip" \
     https://alkitabdigital.my.id/canvaskit/canvaskit.wasm | grep -i content-encoding
   curl -sI -H "Accept-Encoding: br, gzip" \
     https://alkitabdigital.my.id/sqlite3.wasm | grep -i content-encoding
   ```
   Harus muncul `content-encoding`. Kalau kosong (LiteSpeed menolak kompresi
   wasm), jalur cadangan: Opsi B (`--no-web-resources-cdn`).
4. Uji di iPhone: catat waktu sampai layar unduh muncul, sebelum vs sesudah.

## Addendum 2026-11-28: wasm tidak bisa dikompres lewat `.htaccess`

Setelah deploy, pengukuran produksi menunjukkan `canvaskit/canvaskit.wasm`
tetap dikirim utuh untuk `Accept-Encoding: br`, `gzip`, maupun `identity`
(7.052.864 B identik, tanpa `Content-Encoding`). Tipe lain (`ttf`, `json`,
`svg`, `js`) terkompresi, jadi directive-nya dihormati — LiteSpeed
mengecualikan `application/wasm` secara khusus.

Solusi yang dipakai (tetap self-host, tanpa dependensi pihak ketiga):

1. `release_web.sh` mengompresi setiap `build/web/**/*.wasm` menjadi
   `<berkas>.wasm.br` dengan `brotli -q 11`, dan gagal keras kalau `brotli`
   tidak terpasang.
2. `web/.htaccess` menyajikan `.br` bila klien mendukung:
   `RewriteCond %{HTTP:Accept-Encoding} br` + `RewriteCond %{REQUEST_FILENAME}\.br -f`
   → `RewriteRule ^(.+\.wasm)$ $1.br [L]`, lalu `<FilesMatch "\.wasm\.br$">`
   memasang `ForceType application/wasm`, `Content-Encoding br`,
   `Vary: Accept-Encoding`.

Hasil terukur (Apache 2.4.67 lokal, artifact asli):

| Berkas | Mentah | `.br` |
|---|---|---|
| `canvaskit/canvaskit.wasm` | 7.052.864 | 2.202.737 |
| `canvaskit/chromium/canvaskit.wasm` | 5.678.018 | 1.603.734 |
| `main.dart.wasm` | 3.720.320 | 1.063.286 |
| `sqlite3.wasm` | 730.989 | 304.595 |

Biaya: tar upload 14 MB → 21 MB karena berkas mentah dan `.br` sama-sama
dikirim (klien tanpa brotli tetap jalan). Unduhan klien tetap turun.

Diperbaiki juga dari review: line-continuation `AddOutputFilterByType`
digabung satu baris (risiko 500 seluruh situs bila parser LiteSpeed
menolaknya), assertion `.symbols` di `release_web.sh`, dan `find` rekursif
sehingga `canvaskit/chromium/canvaskit.js.symbols` ikut terhapus.
