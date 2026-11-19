# Belajar Bersama (Catatan JSON + Bookmark Bertag) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Tambah layar Catatan Saya (ekspor/impor catatan sebagai file JSON), sheet Ekspor dan Impor, serta layar Bookmark bertag dengan pencarian tag/isi ayat yang menyorot hasil.

**Architecture:** Semua perubahan di FigCraft, frame 390×844. Nav `Catatan` membuka frame `Catatan Saya` dengan segmented `Catatan | Bookmark`; sheet Ekspor/Impor sebagai overlay terpisah; keadaan terpilih dan keadaan hasil cari digambar sebagai frame/keadaan sendiri karena FigCraft tanpa logika.

**Tech Stack:** FigCraft MCP (`figcraft-app`): `batch`, `node.create`, `node.set`, `node.reorder`, `proto.interaction.add`, `screenshot`.

**Spec:** `docs/superpowers/specs/2026-11-16-mockup-v2-design.md` (Revisi 3)

## Global Constraints

- Frame 390 lebar; sheet overlay ≤ 844 tinggi.
- Warna: navy `#1A237E`, aksen `#FFB300`, permukaan `#FFFFFF`, teks `#212121`, sekunder `#757575`, garis `#E0E0E0`, latar `#F5F5F5`, sorotan cari `#FFF3C4`.
- Font Inter; judul sheet 16 bold navy; label/ikon `#757575`; teks minimal 12.
- Kontras teks vs latar ≥ 4.5:1; aksen hanya untuk badge/ring, bukan teks kecil.
- Gradient hanya lewat `fills:[{type:"linearGradient", stops:[...]}]`; `fill` hanya warna.
- `strokeSides` menerima boolean `[top,right,bottom,left]`.
- Prototype trigger hanya `onClick|onHover|onPress|onDrag|mouseEnter|mouseLeave|mouseDown|mouseUp|afterDelay|keyPress`.
- Repo bukan git; tidak ada commit. Verifikasi = screenshot + `get_node`.

## Review Focus

- Nama file JSON panjang (`alkitab-catatan-rina-2026-11-16.json`) tidak boleh meluber di kartu — harus wrap/ellipsis dalam lebar 358.
- Catatan hasil impor harus tetap jelas asalnya (`Dari Rina`) tanpa warna saja.
- Sorotan cari hanya potongan cocok, bukan seluruh kartu; teks di luar sorotan kontras normal.
- Chip tag panjang (`penciptaan`, `kasih-allah`) tidak boleh memecah layout horizontal.
- Tombol aksi utama (`Bagikan file JSON`, `Impor 2 catatan`) harus ≥ 44 tinggi.

---

### Task 1: Frame `Catatan Saya` (mode daftar)

**Files:** FigCraft page 1 — frame baru di `x:480, y:2200`.

**Interfaces:**
- Produces: frame id `cs` (Catatan Saya), galeri kartu `CS List`, kolom cari `CS Search`, baris chip `CS Tags`.

- [ ] **Step 1:** Buat frame 390×844 `fill #F5F5F5`, nama `9 · Catatan Saya`, isi: app bar navy tinggi 56 (judul `Catatan Saya` 16 bold putih, tombol kanan `Impor` teks putih 12 bold di pill `#FFFFFF1A`), segmented `Catatan | Bookmark` (pola sama frame 723: track `#F5F5F5` radius 10 padding 4, segmen aktif putih radius 8, label aktif navy bold 12), kolom cari tinggi 40 `#FFFFFF` stroke `#E0E0E0` radius 12 dengan ikon kaca + placeholder `Cari catatan, tag, atau ayat`, baris chip tag (`Semua` navy aktif, `penciptaan`, `janji`, `doa`), daftar 3 kartu catatan putih radius 12 stroke `#E0E0E0` padding 12/16: referensi `Kejadian 1:3` 13 bold navy + baris tag `#penciptaan` 11 `#757575`, kutipan 13 `#212121` 2 baris, footer `12 Nov · TB`.
- [ ] **Step 2:** Tambah satu kartu hasil impor: footer `Dari Rina` + badge `#FFF3C4` teks `Impor`.
- [ ] **Step 3:** Screenshot frame; Expected: lebar 390, tinggi ≤ 844, tidak ada teks terpotong.

### Task 2: Keadaan mode pilih + bar ekspor

**Files:** FigCraft — duplikat frame Task 1.

**Interfaces:**
- Consumes: `Catatan Saya` dari Task 1.
- Produces: frame `csSel` (mode pilih).

- [ ] **Step 1:** Duplikat frame Task 1 → nama `9a · Catatan Saya — Pilih`, geser `x:900`. Ganti tombol kanan jadi `Batal` (teks navy di pill putih), tambah kotak centang 20×20 radius 5 di kiri tiap kartu (2 tercentang: isi `#1A237E` + centang putih).
- [ ] **Step 2:** Tambah bar bawah menempel: `#FFFFFF` stroke atas `#E0E0E0`, padding 12/16: kiri `2 dipilih` 12 bold navy, kanan tombol `Ekspor 2 catatan` tinggi 44 radius 12 `#1A237E` teks putih 13 bold.
- [ ] **Step 3:** Screenshot; Expected: bar tidak menutupi kartu terakhir, tinggi total ≤ 844.

### Task 3: Sheet `Ekspor`

**Files:** FigCraft — frame sheet di `x:1320, y:2200`.

**Interfaces:**
- Consumes: seleksi dari Task 2.

- [ ] **Step 1:** Frame `10 · Ekspor Catatan` 390 lebar, `fill #FFFFFF`, radius atas 24, padding 16, gap 12, hug tinggi: handle 40×4 `#E0E0E0`; judul `Ekspor Catatan` 16 bold navy; sub `2 catatan terpilih` 12 `#757575`.
- [ ] **Step 2:** Kartu file: kotak ikon dokumen 36×36 `#E7E9F7` radius 8; nama file `alkitab-catatan-rina-2026-11-16.json` 12 `#212121` (wrap 2 baris), meta `File JSON · ±4 KB` 11 `#757575`, catatan `Bisa dibuka tanpa internet` 11 `#757575`.
- [ ] **Step 3:** Tiga baris tujuan (ikon + label + chevron): `WhatsApp`, `Google Drive`, `Simpan file`.
- [ ] **Step 4:** Tombol `Bagikan file JSON` tinggi 48 radius 12 `#1A237E` teks putih 14 bold. Screenshot; Expected: nama file tidak meluber.

### Task 4: Sheet `Impor`

**Files:** FigCraft — frame sheet di `x:1740, y:2200`.

**Interfaces:**
- Consumes: struktur file JSON di spec.

- [ ] **Step 1:** Sheet `11 · Impor Catatan`: handle, judul `Impor Catatan`, sub `File dari Rina · 16 Nov 2026`.
- [ ] **Step 2:** Kartu pratinjau: baris `3 catatan · 2 tag` 13 bold navy, baris `Kejadian 1, Kejadian 3, Mazmur 23` 12 `#757575`; daftar 3 baris centang — 2 tercentang (`Kejadian 1:3`, `Mazmur 23:1`), 1 tidak (`Kejadian 3:16`) dengan label `Sudah ada` 11 `#757575` + ikon info.
- [ ] **Step 3:** Tombol `Impor 2 catatan` tinggi 48 `#1A237E`; tautan `Pilih file lain` 12 navy center.
- [ ] **Step 4:** Screenshot; Expected: sheet ≤ 844, 3 baris terlihat penuh.

### Task 5: Frame `Bookmark` + kartu bertag

**Files:** FigCraft — frame baru `x:2160, y:2200`.

**Interfaces:**
- Consumes: segmented dari Task 1 (Bookmark aktif, Catatan tidak).

- [ ] **Step 1:** Duplikat struktur Task 1 → `9b · Bookmark`. App bar navy `Bookmark`; segmented dengan `Bookmark` aktif; kolom cari `Cari tag atau isi ayat`; chip tag `Semua` aktif, `penciptaan`, `janji`, `doa`, `kasih`.
- [ ] **Step 2:** 3 kartu ayat putih radius 12 stroke `#E0E0E0` padding 12/16: referensi `Kejadian 1:3` 13 bold navy + ikon bookmark terisi `#1A237E` kanan; teks ayat 13 `#212121` 2 baris; baris tag chip kecil radius 6 `#F5F5F5` label 11 `#757575`.
- [ ] **Step 3:** Screenshot; Expected: semua kartu utuh, tinggi ≤ 844.

### Task 6: Keadaan hasil cari Bookmark + sorotan

**Files:** FigCraft — duplikat Task 5.

**Interfaces:**
- Consumes: kartu Task 5.
- Produces: frame `9c · Bookmark — Hasil cari`.

- [ ] **Step 1:** Duplikat → nama `9c · Bookmark — Hasil cari`, geser `x:2580`. Isi kolom cari `penciptaan` + kursor; tambah baris `2 hasil untuk “penciptaan”` 11 `#757575`.
- [ ] **Step 2:** Pada teks ayat kartu 1, buat kotak sorotan `#FFF3C4` radius 2 di belakang potongan kata yang cocok — FigCraft tanpa styledRuns, jadi pecah jadi 3 text node sejajar (sebelum / cocok / sesudah) memakai satu baris horizontal auto layout.
- [ ] **Step 3:** Screenshot; Expected: sorotan hanya di potongan kata, teks lain tetap `#212121`, kontras teks di atas `#FFF3C4` ≥ 4.5:1.

### Task 7: Sambungkan interaksi

**Files:** FigCraft prototype.

- [ ] **Step 1:** Nav `Catatan` (id 495/546/597) → `navigate` frame `Catatan Saya` (bukan overlay). Nav lain tetap. Tambah `navigate` kembali ke frame baca dari app bar `Catatan Saya`.
- [ ] **Step 2:** Segmented: `Bookmark` (Task 1) → navigate `9b`; `Catatan` (Task 5) → navigate `9 · Catatan Saya`. Tombol `Impor` → openOverlay sheet Impor; `Pilih` → navigate `9a`; `Batal` → navigate `9`; `Ekspor 2 catatan` → openOverlay sheet Ekspor.
- [ ] **Step 3:** `Bagikan file JSON` → closeOverlay. `Pilih file lain` → closeOverlay. `Impor 2 catatan` → closeOverlay.
- [ ] **Step 4:** Verifikasi: `get_node` tiap pemicu, cetak daftar interaksi; Expected: tiap id punya tepat satu aksi yang dituju, tanpa dest ganda.

### Task 8: Catat ke spec

- [ ] **Step 1:** Tambahkan ke spec bagian Revisi 3 daftar id frame final + perilaku segmented. Tanpa commit (repo bukan git).
