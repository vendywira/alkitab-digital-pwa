# backend.md
# MASTER SPEC — FLASK BACKEND (Alkitab API)

> INSTRUKSI UNTUK AI:
> File ini adalah aturan wajib untuk semua kode backend di folder `alkitab-backend/`.
> Baca menyeluruh sebelum menulis kode. Jika ada konflik dengan permintaan user, tanyakan dulu.
> File ini adalah kontrak. Jangan menyimpang tanpa persetujuan.

---

## 1. Identitas Proyek

- Nama: `alkitab-backend`
- Framework: Flask 3.x (Python 3.11+)
- Deployment: cPanel Shared Hosting (Phusion Passenger)
- Domain: `https://api.alkitab-anda.com`
- Tugas: Sajikan `manifest.json` + file ZIP (`alkitab_content.db`) untuk Flutter PWA.

---

## 2. Aturan Keras (Non-Negotiable)

### 2.1 Resource & Lingkungan
- Hanya Flask. Tanpa ORM berat, tanpa Celery, tanpa Redis.
- `sqlite3` & `zipfile` dari Python stdlib — tidak perlu library tambahan.
- Deployment via cPanel `Setup Python App` (Passenger).
- Folder `data/output/` writable oleh user cPanel.

### 2.2 Keamanan
- DILARANG expose `build_content.py` atau `schema_content.sql` via HTTP.
- Blokir via `.htaccess`: `FilesMatch "\.(py|sql)$"` → `Require all denied`.
- Endpoint download hanya izinkan file `.zip` di `data/output/` (whitelist).
- Gunakan `send_from_directory` Flask (anti path traversal).
- DILARANG hardcode path absolut — pakai `os.path.dirname(__file__)`.
- `.env` tidak boleh di-commit / diakses web.

### 2.3 Build & Update
- `build_content.py` dijalankan manual via SSH atau cron job, bukan via HTTP.
- Setiap update data → increment `version` di manifest.
- Checksum SHA-256 WAJIB dihitung ulang setiap rebuild.
- DILARANG auto-rebuild dari trigger HTTP.

### 2.4 Kontrak dengan Frontend
- Response `/api/manifest` WAJIB sesuai skema di §4 (jangan ubah field).
- `content.version` integer, monotonic naik.
- `verses.id` WAJIB STABIL antar versi (formula deterministik §6).
- DILARANG mengubah `id` ayat tanpa `migration.json`.

---

## 3. Struktur Folder

Struktur folder backend:

- `alkitab-backend/app.py`
- `alkitab-backend/build_content.py`
- `alkitab-backend/passenger_wsgi.py`
- `alkitab-backend/requirements.txt`
- `alkitab-backend/schema_content.sql`
- `alkitab-backend/.htaccess`
- `alkitab-backend/data/json/pl/`
- `alkitab-backend/data/json/pb/`
- `alkitab-backend/data/output/alkitab_content.db`
- `alkitab-backend/data/output/alkitab_tb_v{N}.zip`
- `alkitab-backend/data/output/manifest.json`
- `alkitab-backend/.env` (opsional, jangan commit)

Aturan folder:
- Jangan taruh file publik di luar `data/output/`.
- `build_content.py` & `schema_content.sql` di root (di luar web root publik).
- `data/output/` satu-satunya folder yang di-serve via HTTP.

---

## 4. Kontrak Endpoint

### `GET /api/translations`

Katalog semua terjemahan yang bisa diunduh client. Response 200:

    { "translations": [ <entri berskema `/api/manifest`>, ... ] }

- Sumber: `data/output/translations.json` (opsional, list atau `{"translations": [...]}`)
  ditambah `data/output/manifest.json` yang selalu ikut dan didahulukan.
- Entri didedupe berdasarkan `translation.id`.
- Jika tidak ada entri sama sekali → 503.
- Client mengunduh tiap entri lewat `zip_url` di `content` dan mengaktifkannya satu per satu
  (satu terjemahan aktif pada satu waktu).

### `GET /api/manifest`

Tanpa query: entri `data/output/manifest.json` (terjemahan default).
Dengan `?id=<translation.id>`: entri yang cocok dari katalog `/api/translations`
(404 bila tidak ada).

Response 200:

    {
      "translation": {
        "id": "tb",
        "name": "Terjemahan Baru",
        "abbreviation": "TB",
        "language": "id"
      },
      "content": {
        "version": 3,
        "last_updated": "2025-11-20T10:00:00+00:00",
        "zip_url": "/api/download/alkitab_tb_v3.zip",
        "zip_size": 4500000,
        "zip_checksum": "sha256:abc123...",
        "db_filename": "alkitab_content.db",
        "db_schema_version": 2
      },
      "audio_packages": [],
      "audio": {
        "id": "tbsuara",
        "name": "TB Alkitab Suara",
        "base_url": "https://media.sabda.org/alkitab_audio/tb_alkitabsuara",
        "karaoke_version": "tbsuara",
        "has_timings": true,
        "testaments": ["PL", "PB"]
      }
    }

- Jika manifest belum ada → 503 dengan pesan jelas.
- Jika manifest rusak → 500.

### `GET /api/download/<filename>`

- Hanya file `.zip` di `data/output/`.
- `filename` tidak boleh mengandung `..` atau `/`.
- Response: file ZIP (`application/zip`, `as_attachment=True`).
- Jika tidak ada → 404.

### `GET /api/audio/timings`

Query: `version` (mis. `tbsuara`), `book` (1–66 urutan kanonik), `chapter`.

Response 200:

    {
      "version": "tbsuara",
      "book": 1,
      "chapter": 1,
      "audio_url": "https://media.sabda.org/.../mp3/mobile/01_kejadian/01_kej01.mp3",
      "verses": [{"verse": 1, "begin": 30.52, "end": 37.06}]
    }

Server mem-parse halaman karaoke SABDA sekali lalu menyimpan cache JSON di
`data/cache/audio_timings/`. Parameter tidak valid → 400; upstream gagal →
502. Manifest punya blok `audio` (`id`, `name`, `base_url`,
`karaoke_version`, `has_timings`, `testaments`, `books`) untuk memetakan
terjemahan ke sumber audio. `testaments` berisi `PL`, `PB`, atau keduanya sesuai
cakupan audio yang benar-benar ada; client memakainya untuk menyembunyikan tombol
audio di perjanjian yang tidak didukung. `books` (opsional) berisi nomor kitab
kanonik 1-66 yang punya audio, untuk versi yang cakupannya tidak merata (mis.
TORAJA hanya Matius: `[40]`); bila tidak ada/kosong, semua kitab di `testaments`
dianggap tersedia. Kedua field opsional: client lama yang tidak mengenalnya
menganggap cakupannya `PL` + `PB` untuk semua kitab.

### `GET /api/verse`

Teks satu ayat atau rentang ayat untuk tautan berbagi. Query: `translation`
(default `tb`, id dari `/api/translations`), `book` (slug `yoh`/`mzm`/`1sa`,
atau nomor kanonik 1–66 untuk kompatibilitas), `chapter`, `verse` (nomor ayat,
atau rentang `16-18` dalam pasal yang sama; maksimal 50 ayat).

Response 200:

    {
      "translation": {
        "id": "tb", "name": "Terjemahan Baru",
        "abbreviation": "TB", "language": "id"
      },
      "book": {"order": 43, "name": "Yohanes", "slug": "yoh", "abbr": "Yoh"},
      "chapter": 3,
      "verse": 16,
      "verse_end": 18,
      "reference": "Yohanes 3:16–18",
      "text": "Karena begitu besar kasih Allah ...",
      "copyright": "SABDAweb",
      "source": "https://alkitab.sabda.org",
      "share_url": "https://alkitabdigital.my.id/tb/yoh/3/16-18"
    }

Untuk ayat tunggal, `verse_end` tidak dikirim dan `reference`/`share_url`
memakai satu nomor ayat.

Teks diambil on-demand dari MCP resmi SABDA (`POST https://mcp.sabda.org/alkitab/`,
tool `get_bible_verse`); backend **tidak menyimpan Alkitab di database**. Hasil
di-cache di memori proses selama 6 jam (maks 1000 ayat) agar crawler media sosial
tidak membanjiri SABDA. Parameter tidak valid → 400; ayat/terjemahan tidak ada →
404; SABDA gagal dihubungi → 502.

Respons membawa `Cache-Control: public, max-age=21600, stale-while-revalidate=86400`
dan `ETag`; permintaan dengan `If-None-Match` yang cocok dijawab 304. Endpoint
dibatasi 120 permintaan/menit per IP (429) agar crawler tidak membanjiri SABDA.

### `GET /api/commentary`

Tafsiran satu ayat atau rentang untuk layar "Tafsiran" di aplikasi. Query:
`book` (slug `yoh` atau nomor 1–66), `chapter`, `verse` (nomor ayat atau
rentang `1-3` dalam pasal yang sama; maksimal 50 ayat).

Response 200:

    {
      "reference": "Yohanes 3:16",
      "book": {"order": 43, "name": "Yohanes"},
      "chapter": 3,
      "verse": 16,
      "blocks": [
        {"type": "text", "text": "Dalam pasal ini diceritakan tentang:", "depth": 0},
        {"type": "heading", "text": "Percakapan Kristus dengan Nikodemus (3:1-21)", "depth": 0},
        {"type": "text", "text": "I. Siapa Nikodemus ini. ...", "depth": 0},
        {"type": "text", "text": "Inilah seorang Farisi, ...", "depth": 1}
      ],
      "source": "https://alkitab.sabda.org"
    }

Sumber: MCP SABDA `get_commentary`. HTML diubah server menjadi blok terstruktur:
`type` = `heading`/`text`, `depth` = tingkat outline (penanda I., (1), [1] dari
sumber dipertahankan di `text`; daftar `type="none"` tidak diberi bullet),
artefak penanda hilang (`. `) dibuang, entity didekode, tag lain dibuang.
Client menampilkan indentasi `depth` (maks 4 tingkat) dan judul tebal. Hasil
di-cache di memori backend 6 jam (maks 200 ayat). Input tidak valid → 400; tidak
ada tafsiran → 404; SABDA gagal → 502. Respons memakai `Cache-Control`/`ETag`
yang sama dengan `/api/verse`; tafsiran kosong juga dijawab 404 agar klien bisa
menampilkan "Belum ada tafsiran" alih-alih pesan koneksi.

Untuk rentang, SABDA tidak mengirim catatan bila referensinya berupa rentang,
jadi backend mengambil tiap ayat (cache per ayat dipakai ulang), melewati ayat
tanpa tafsiran, lalu menggabungkan catatan identik per perikop. Respons rentang
memakai `sections` dan tidak mengirim `blocks` di tingkat atas:

    {
      "reference": "Kejadian 1:1–3",
      "book": {"order": 1, "name": "Kejadian", "slug": "kej"},
      "chapter": 1, "verse": 1, "verse_end": 3,
      "sections": [
        {"reference": "Kejadian 1:1–2", "verse": 1, "verse_end": 2,
         "blocks": [{"type": "text", "text": "...", "depth": 0}]},
        {"reference": "Kejadian 1:3", "verse": 3, "verse_end": 3,
         "blocks": [{"type": "text", "text": "...", "depth": 0}]}
      ],
      "source": "https://alkitab.sabda.org"
    }

Ayat tunggal tetap memakai bentuk `blocks` lama tanpa `sections`. Hasil gabungan
rentang ikut di-cache (kunci tersendiri) selama 6 jam, jadi membuka ulang rentang
yang sama tidak menghitung dedupe lagi.

Client menyimpan tafsiran yang pernah dibuka di storage lokal
(`commentary_v1_<book>_<chapter>_<verse>.json`, atau `..._<verse>-<akhir>.json`
untuk rentang, IndexedDB di web / file di native) dan menampilkannya langsung
saat dibuka lagi, termasuk offline. Saat online, versi baru menggantikan cache.
Bila belum pernah dibuka dan offline, layar menampilkan pesan "Tidak ada
koneksi…" + tombol "Coba lagi".

### Halaman berbagi (di situs PWA, bukan di backend)

Tautan yang dibagikan:
`https://alkitabdigital.my.id/<translation>/<book-slug>/<chapter>/<verse>` atau
`.../<verse-akhir>` untuk rentang (mis. `/tb/yoh/3/16`, `/tb/mzm/23/1`,
`/tb/kej/1/1-3`). Slug kitab sama dengan `canonBookSlugs`
di `lib/core/db/book_data.dart` (huruf kecil dari `BOOK_CODES` backend).
Halaman statis `web/s.html` di build Flutter Web menangani URL itu (rewrite
`.htaccess`) dan memilih salah satu:

- **Paket Alkitab sudah tersimpan lokal** (`localStorage flutter.content_version`
  > 0) → tujuan dititipkan di `localStorage flutter.alkitab_open_verse`
  (`<book>/<chapter>/<verse>` atau `<book>/<chapter>/<verse-akhir>`), lalu
  redirect ke `/#/ayat/...`. Engine Flutter
  bisa menormalkan URL saat boot, jadi route dibaca dari titipan itu; aplikasi
  membuka ayat dari DB lokal (tanpa jaringan) lalu pindah ke tab Baca.
- **Belum ada paket** → memanggil `/api/verse` di backend dan menampilkan ayat
  tanpa mengunduh paket.

UI halaman ini hanya menampilkan Alkitab Digital — nama/kredit SABDA tidak
ditampilkan. Teks disisipkan lewat `textContent`, bukan `innerHTML`. Route
aplikasi memakai terjemahan aktif di perangkat, bukan terjemahan di tautan;
paket tidak pernah diunduh otomatis untuk tautan.

Halaman utama (`index.html`) membawa meta Open Graph/Twitter umum (judul,
deskripsi, ikon 512 px), sedangkan tautan ayat memakai `s.html` yang judulnya
diisi JavaScript. Karena crawler tidak menjalankan JavaScript, pratinjau media
sosial untuk tautan ayat tetap menampilkan judul umum, bukan teks ayat. Kalau
pratinjau per-ayat dibutuhkan, halaman harus dirender server.

### `GET /api/health`

Response 200:

    { "status": "ok", "manifest_exists": true, "translations": 1 }

Implementasi `app.py`:

    import json, os
    from flask import Flask, jsonify, send_from_directory, abort

    BASE_DIR = os.path.dirname(os.path.abspath(__file__))
    OUTPUT_DIR = os.path.join(BASE_DIR, "data", "output")
    MANIFEST_PATH = os.path.join(OUTPUT_DIR, "manifest.json")

    app = Flask(__name__)

    @app.route("/api/manifest", methods=["GET"])
    def get_manifest():
        if not os.path.exists(MANIFEST_PATH):
            abort(503, description="Manifest belum tersedia.")
        with open(MANIFEST_PATH, "r", encoding="utf-8") as f:
            return jsonify(json.load(f))

    @app.route("/api/download/<filename>", methods=["GET"])
    def download_zip(filename):
        if not filename.endswith(".zip"):
            abort(400, description="Hanya file ZIP yang diizinkan.")
        safe_path = os.path.join(OUTPUT_DIR, filename)
        if not os.path.isfile(safe_path):
            abort(404, description="File tidak ditemukan.")
        return send_from_directory(OUTPUT_DIR, filename, as_attachment=True)

    @app.route("/api/health", methods=["GET"])
    def health():
        return jsonify({"status": "ok", "manifest_exists": os.path.exists(MANIFEST_PATH)})

    if __name__ == "__main__":
        app.run(host="127.0.0.1", port=5000, debug=True)

---

## 5. Skema SQLite (`alkitab_content.db`)

    CREATE TABLE translations (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      abbreviation TEXT NOT NULL,
      language TEXT NOT NULL,
      version INTEGER NOT NULL,
      last_updated TEXT
    );

    CREATE TABLE books (
      id INTEGER PRIMARY KEY,
      name TEXT NOT NULL,
      testament TEXT NOT NULL,
      order_no INTEGER NOT NULL,
      chapter_count INTEGER NOT NULL
    );

    CREATE TABLE verses (
      id INTEGER PRIMARY KEY,
      book_id INTEGER NOT NULL,
      chapter INTEGER NOT NULL,
      verse INTEGER NOT NULL,
      text TEXT NOT NULL,
      pericope TEXT
    );

    CREATE INDEX idx_verses_lookup ON verses(book_id, chapter, verse);

- `alkitab_content.db` hanya berisi tabel di atas.
- `verses.pericope` = judul perikop yang memuat ayat itu. Ayat sebelum judul
  pertama mewarisi judul pasal sebelumnya (perikop lintas pasal); NULL hanya
  untuk Kid 1:1 (superskripsi).
- Judul perikop sudah dinormalkan di server (title case EYD): tiap kata kapital
  kecuali kata depan, kata hubung, partikel, dan kata sandang (`di`, `ke`, `dan`,
  `yang`, `untuk`, `para`, …); kata pertama judul dan kata pertama setelah
  `—`/`:` tetap kapital. Klien menampilkan apa adanya dari DB.
- Data user (`highlights`, `bookmarks`) TIDAK BOLEH ada di sini — itu tanggung jawab `user_data.db` di Flutter.

---

## 6. Verse ID Stability (KRITIS)

- Formula deterministik: `id = book_order * 1_000_000 + chapter * 1_000 + verse`.
- Contoh: Kejadian 1:1 → `1 * 1_000_000 + 1 * 1_000 + 1 = 1001001`.
- DILARANG mengubah `id` ayat tanpa menyertakan `migration.json` di ZIP:

    { "old_id_map": { "1001001": "2001001" } }

- Flutter akan apply mapping ke `user_data.db` dalam transaksi.

Implementasi:

    def compute_verse_id(book_order: int, chapter: int, verse: int) -> int:
        return book_order * 1_000_000 + chapter * 1_000 + verse

---

## 7. Alur Build

    # 1. Update JSON sumber (dari repo alkitab-api)
    cp -r alkitab-api/lib/pl data/json/
    cp -r alkitab-api/lib/pb data/json/

    # 2. Generate konten (increment version!)
    python build_content.py --version 4

    # 3. Restart app
    touch tmp/restart.txt

Yang dilakukan `build_content.py`:

1. Hapus DB lama (jika ada).
2. Buat skema dari `schema_content.sql`.
3. Insert translation.
4. Loop 66 kitab → baca JSON → insert books & verses (batch).
5. Commit DB.
6. Zip DB → `alkitab_tb_v{N}.zip`.
7. Hitung SHA-256 ZIP.
8. Tulis `manifest.json`.

Aturan script:
- Jangan jalankan via HTTP.
- Idempotent: rebuild dengan version sama = hasil sama (kecuali timestamp).
- Print progress (kitab, jumlah ayat) untuk audit.
- Exit non-zero jika ada error (agar cron tahu).

---

## 8. Deployment cPanel

1. Upload folder ke `~/alkitab-backend/`.
2. cPanel → Setup Python App:
   - Python: 3.11+
   - App root: `alkitab-backend`
   - Startup file: `passenger_wsgi.py`
   - App URL: subdomain `api.alkitab-anda.com`
3. Install deps: `pip install -r requirements.txt` via cPanel atau SSH.
4. Jalankan build pertama via SSH:

    python build_content.py --version 1

5. Restart app via cPanel.
6. Test:

    curl https://api.alkitab-anda.com/api/health
    curl https://api.alkitab-anda.com/api/manifest

Contoh `passenger_wsgi.py`:

    import sys, os

    INTERP = os.path.join(os.path.expanduser("~"), "virtualenv", "alkitab-backend", "3.11", "bin", "python3")
    if sys.executable != INTERP and os.path.exists(INTERP):
        os.execl(INTERP, INTERP, *sys.argv)

    sys.path.insert(0, os.path.dirname(__file__))
    from app import app as application

---

## 9. Checklist Sebelum Selesai

- [ ] `manifest.json` sesuai skema §4.
- [ ] `zip_checksum` valid & diperbarui setiap rebuild.
- [ ] `content.version` increment saat update.
- [ ] `verses.id` stabil (formula deterministik).
- [ ] `.py` & `.sql` diblokir dari akses web.
- [ ] `data/output/` writable.
- [ ] `passenger_wsgi.py` path `INTERP` benar.
- [ ] `build_content.py` idempotent & exit non-zero saat error.
- [ ] Tidak ada dependency di luar Flask (+ opsional `python-dotenv`).
- [ ] Health check OK.
- [ ] `build_content.py` tidak bisa diakses via HTTP.

---

## 10. Commands Reference

    # Setup (sekali)
    python -m venv venv
    source venv/bin/activate
    pip install -r requirements.txt

    # Build konten (setiap update)
    python build_content.py --version N

    # Dev server (lokal)
    python app.py

    # Cek health
    curl http://127.0.0.1:5000/api/health

---

## 11. Cron Job (Opsional)

    # Setiap hari jam 3 pagi
    0 3 * * * cd ~/alkitab-backend && \
      git pull origin main && \
      python build_content.py --version $(date +%Y%m%d) && \
      touch tmp/restart.txt

Catatan: Gunakan version berbasis timestamp agar selalu increment.

---

## 12. Prinsip Penutup

> Backend sederhana. Hanya manifest + ZIP. Tidak ada API per-ayat — Flutter baca dari DB lokal.
>
> Stability dulu. `verses.id` harus stabil antar versi. Tanpa ini, sync akan merusak data user.
>
> Keamanan wajib. Blokir `.py`/`.sql`, whitelist `.zip`, jangan auto-rebuild dari HTTP.
>
> Checksum adalah kontrak. Tanpa verifikasi SHA-256, Flutter tidak boleh pakai DB.
>
> File ini adalah kontrak. Jika AI butuh menyimpang, AI harus bertanya dulu.