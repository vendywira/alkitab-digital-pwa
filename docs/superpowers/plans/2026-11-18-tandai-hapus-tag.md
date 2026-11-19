# Tandai, Hapus, Tag Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Hapus tombol `Pilih`, masuk mode tandai dari kartu, tambah aksi `Tag` dan `Hapus` (dengan undo), serta multi-tag untuk catatan dan bookmark.

**Architecture:** Mode tandai sudah ada di frame 1087; perbarui bar-nya menjadi tiga aksi dan sembunyikan nav. Tambah sheet `17 · Tag`, frame `18 · Catatan Dihapus` untuk snackbar undo, dan `13a · Bookmark — Pilih`. Editor 1492 dapat baris chip tag. Semua pintu masuk lewat gesture kartu karena FigCraft tidak punya tekan-lama.

**Tech Stack:** FigCraft MCP: `batch`, `node.create`, `node.set`, `node.reorder`, `edit.duplicate`, `edit.delete`, `proto.interaction.add`, `screenshot`, `get_node`.

**Spec:** `docs/superpowers/specs/2026-11-16-mockup-v2-design.md` (Revisi 7)

## Global Constraints

- 390×844; nav 80px karena komponen `Tab Bar` 1818.
- Warna: navy `#1A237E`, amber `#FFB300`, merah hapus `#B00020`, teks `#212121`, sekunder `#757575`, garis `#E0E0E0`, sorotan `#FFF3C4`.
- Tombol aksi ≥ 44 tinggi; destructif hanya `Hapus`.
- Mode tandai: nav disembunyikan, bar aksi di dasar.
- Tag: multi-pilih, satu item banyak tag.

## Review Focus

- Kartu tanpa aksi `Pilih` tetap bisa membuka editor (ketuk) dan mode tandai (geser).
- `Hapus` di prototipe selalu punya jalan kembali (`Urungkan`).
- Jumlah item di `Simpan untuk N item` cocok dengan `N dipilih`.
- Sheet tag dari catatan dan bookmark memakai chip yang sama.

---

### Task 1: Bersihkan app bar Catatan Saya

**Files:** FigCraft frame 1013 (App Bar 1014).

- [ ] **Step 1:** Hapus `Pilih Button` 1490 (dan label 1491).
- [ ] **Step 2:** Screenshot; Expected: app bar `Catatan Saya` kiri, `Impor` kanan, tanpa `Pilih`.

### Task 2: Bar aksi 1087 + masuk mode tandai

**Files:** FigCraft frame 1087 (Export Bar 1167, Bottom Nav 1871), frame 1013 (kartu 1037).

- [ ] **Step 1:** Ubah `Selected Count` 1168 menjadi `2 dipilih`.
- [ ] **Step 2:** Tambah `Tag Button` dan `Hapus Button` (tinggi 44, radius 12) di 1167: `Ekspor` navy, `Tag` putih bergaris, `Hapus` teks `#B00020`. Hapus `Export Label` lama bila perlu.
- [ ] **Step 3:** Sembunyikan `Bottom Nav` 1871; pindahkan 1167 ke `y:764` setinggi 80.
- [ ] **Step 4:** Tambah interaksi: kartu 1037 `onDrag` → 1087.
- [ ] **Step 5:** Screenshot 1087; Expected: 3 tombol muat, `2 dipilih` terbaca, nav tidak ada.

### Task 3: Sheet `17 · Tag`

**Files:** FigCraft — frame baru x:880, y:3600.

- [ ] **Step 1:** Overlay 390×360, `position:bottomCenter`: handle, judul `Tag`, subtitle `Berlaku untuk 2 item`, chip `#penciptaan` (aktif navy), `#janji` (aktif), `#doa`, `#kasih`, baris `+ Tag baru`, tombol `Simpan untuk 2 item`.
- [ ] **Step 2:** Interaksi `Simpan` → `closeOverlay`.
- [ ] **Step 3:** Screenshot; Expected: chip >1 aktif, tombol 44.

### Task 4: Frame `18 · Catatan Dihapus` + undo

**Files:** FigCraft — duplikat 1013.

- [ ] **Step 1:** Duplikat 1013, rename `18 · Catatan Dihapus`, posisi x:0, y:4500.
- [ ] **Step 2:** Hapus 2 kartu (Kejadian 1:3 dan Mazmur 23:1) dari daftar.
- [ ] **Step 3:** Tambah snackbar di atas nav: `2 catatan dihapus` + `Urungkan` (amber/navy), tinggi 48.
- [ ] **Step 4:** `Urungkan` → 1013; screenshot; Expected: 2 kartu tersisa + snackbar.

### Task 5: `13a · Bookmark — Pilih`

**Files:** FigCraft — duplikat 1228.

- [ ] **Step 1:** Duplikat 1228, rename `13a · Bookmark — Pilih`, posisi x:1320, y:3600.
- [ ] **Step 2:** App bar: ganti judul jadi `Bookmark`, tombol kanan `Batal`.
- [ ] **Step 3:** Tambah centang di 2 kartu pertama; sembunyikan nav; tambah bar `2 dipilih · Ekspor · Tag · Hapus` di dasar.
- [ ] **Step 4:** `Batal` → 1228; kartu 1305 di 1228 `onDrag` → frame ini.
- [ ] **Step 5:** Screenshot; Expected: nav hilang, 3 aksi.

### Task 6: Baris tag di editor 1492

**Files:** FigCraft frame 1492.

- [ ] **Step 1:** Sisipkan `Tag Row` setelah `Toolbar` 1498: chip `#penciptaan`, `#doa`, `+ Tag` (garis putus/abu).
- [ ] **Step 2:** `+ Tag` → overlay `17 · Tag`.
- [ ] **Step 3:** Screenshot; Expected: body catatan tetap muat 844 atau body di-scroll.

### Task 7: Wiring + audit

**Files:** semua frame di atas.

- [ ] **Step 1:** 1013: `Impor` tetap 1197; chip tag kartu → overlay 17.
- [ ] **Step 2:** 1087: `Ekspor` → 1171, `Tag` → 17, `Hapus` → 18, `Batal` → 1013.
- [ ] **Step 3:** 13a: `Ekspor` → 1171, `Tag` → 17, `Hapus` → 18, `Batal` → 1228.
- [ ] **Step 4:** 18: `Urungkan` → 1013.
- [ ] **Step 5:** `get_node` verifikasi dest tiap tombol; audit dest menggantung = 0, semua frame tercapai.

### Task 8: Spec + kanvas

- [ ] **Step 1:** Tambah id baru ke Revisi 7 (`17`, `18`, `13a`).
- [ ] **Step 2:** Susun kanvas baris baru; screenshot halaman.
