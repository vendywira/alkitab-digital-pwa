# Catatan Kaya (Gaya Teks + Media, Paket Zip) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Layar editor catatan bergaya (tebal/miring/garis bawah/daftar/kutipan) dengan lampiran suara, foto, dan video di dalam alur, plus ekspor/impor sebagai paket `.zip`.

**Architecture:** Frame FigCraft 390×844. Editor dan sheet adalah layar terpisah; gaya teks digambar sebagai text node terpisah karena `styledRuns` tidak didukung; media digambar sebagai kartu tiruan (tidak memutar apa pun).

**Tech Stack:** FigCraft MCP (`figcraft-app`): `batch`, `node.create`, `node.set`, `node.reorder`, `proto.interaction.add`, `screenshot`, `get_node`.

**Spec:** `docs/superpowers/specs/2026-11-16-mockup-v2-design.md` (Revisi 4)

## Global Constraints

- Frame 390 lebar; sheet overlay ≤ 844 tinggi.
- Warna: navy `#1A237E`, aksen `#FFB300`, putih `#FFFFFF`, teks `#212121`, sekunder `#757575`, garis `#E0E0E0`, latar `#F5F5F5`, sorotan `#FFF3C4`.
- Font Inter. Judul sheet 16 bold navy. Teks isi 13–15. Minimal 11 untuk meta.
- Kontras teks ≥ 4.5:1. Aksen hanya badge/ring, bukan teks kecil.
- Teks bergaya: node terpisah dalam satu baris horizontal auto layout; baris tidak boleh wrap.
- Tombol aksi utama ≥ 44 tinggi.
- Bukan repo git: tanpa commit. Verifikasi = `screenshot` + `get_node`.

## Review Focus

- Baris teks bergaya tidak boleh memecah baris di tengah kalimat (lebar 358 dihitung ulang tiap baris).
- Kartu media (suara/foto/video) harus punya label jenis tekstual, bukan hanya ikon atau warna.
- Ukuran paket `12 MB` dan jumlah media harus konsisten antara editor, layar Ekspor, dan layar Impor.
- Tombol putar pada kartu suara/video harus terlihat bisa diketuk (≥ 40 target).
- Toolbar 1 baris harus muat 390 lebar tanpa memotong tombol Lampiran.

---

### Task 1: Frame `5b · Catatan — Editor` (teks bergaya + toolbar)

**Files:** FigCraft page 1 — frame baru `x:480, y:3400`.

**Interfaces:**
- Produces: frame `ed`, toolbar `edToolbar`, body `edBody`.

- [ ] **Step 1:** Frame 390×844 `fill #F5F5F5`, vertical: app bar navy 56 (kiri `‹` 20 + `Catatan · Kejadian 1:3` 16 bold putih, kanan `Tersimpan` 11 `#C5CAE9`), toolbar putih tinggi 48 (stroke bawah `#E0E0E0`) berisi `B` (13 bold), `I` (13 italic), `U` (13 underline), pemisah 1×20, `• Daftar` (11), `❝` (13), spacer fill, `+ Lampiran` (11 bold navy dalam pill `#E7E9F7`).
- [ ] **Step 2:** Body putih radius 12 stroke `#E0E0E0` padding 16, gap 10: baris 1 campuran `Terang pertama adalah ` + `awal karya penciptaan` (tebal 14 #212121) + ` yang layak direnungkan.`; baris 2 `Roh Allah melayang-layang di atas permukaan air.` dengan `melayang-layang` miring; baris 3 `Jadi, terang itu bukan sekadar lampu.` dengan `bukan sekadar` bergaris bawah.
- [ ] **Step 3:** Blok kutipan: baris horizontal gap 8 — garis kiri 3×60 `#FFB300`, teks `“Jadilah terang.” — Kejadian 1:3` 13 italic `#212121`.
- [ ] **Step 4:** Daftar butir: 2 baris, masing-masing bulatan 4 navy + teks 13.
- [ ] **Step 5:** Footer meta 11 `#757575`: `Tersimpan offline · 12 MB · TB`. Screenshot; Expected: lebar 390, tinggi 844, tiap baris satu baris penuh (tidak terpotong).

### Task 2: Media di dalam alur catatan

**Files:** FigCraft — tambah ke body frame Task 1.

**Interfaces:**
- Consumes: `edBody` dari Task 1.

- [ ] **Step 1:** Kartu suara: putih stroke `#E0E0E0` radius 10 padding 10/12, horizontal gap 10 — tombol putar 40×40 navy radius 20 dengan segitiga putih 8, kolom `Suara · Rina` 12 `#212121` + `0:42` 11 `#757575`, track 120×4 `#E0E0E0` dengan isi 54×4 `#1A237E`.
- [ ] **Step 2:** Kartu foto: `fill #C8E6C9` radius 10 tinggi 120 (placeholder), caption `Gambar: langit pagi hari pertama` 11 `#757575` di bawahnya, label pojok `FOTO` badge `#FFFFFF` 10 navy.
- [ ] **Step 3:** Kartu video: `fill #616161` radius 10 tinggi 120, tombol putar 44 putih 70% radius 22 tengah, badge kanan bawah `1:12` putih 10, caption `Video: perenungan 1 menit` 11 `#757575`.
- [ ] **Step 4:** Screenshot; Expected: ketiga kartu muat dalam body tanpa mendorong footer keluar 844.

### Task 3: Sheet `12 · Lampiran`

**Files:** FigCraft — frame sheet `x:920, y:3400`.

**Interfaces:**
- Consumes: tombol `+ Lampiran` Task 1.

- [ ] **Step 1:** Sheet putih radius 24 padding 16 gap 12 hug: handle, judul `Lampiran`, sub `Media disimpan di HP dan ikut saat catatan dibagikan` 11 `#757575`.
- [ ] **Step 2:** Baris `Rekam suara`: ikon mic navy dalam kotak `#E7E9F7` 36, label 13, kanan `● 0:42` 12 `#B00020` + tombol `Stop` tinggi 32.
- [ ] **Step 3:** Baris `Foto dari galeri` dan `Video dari galeri` dengan ikon masing-masing, chevron kanan.
- [ ] **Step 4:** Screenshot; Expected: tinggi sheet ≤ 400, semua baris satu baris.

### Task 4: Ekspor jadi paket zip (`1171`)

**Files:** FigCraft — frame 1171.

- [ ] **Step 1:** Ganti nama file jadi `alkitab-catatan-rina-2026-11-16.zip`; meta `Zip · 12 MB`; note jadi `Berisi catatan.json + 3 media`.
- [ ] **Step 2:** Tambah baris rincian 11 `#757575`: `2 suara · 1 foto · 1 video`.
- [ ] **Step 3:** Ganti label tombol jadi `Bagikan paket .zip` beserta judul sheet `Ekspor Paket`. Screenshot; Expected: nama file 1 baris, sheet ≤ 480.

### Task 5: Impor menampilkan media (`1197`)

**Files:** FigCraft — frame 1197.

- [ ] **Step 1:** Ganti baris hitungan jadi `3 catatan · 2 suara · 1 foto · 12 MB`.
- [ ] **Step 2:** Baris `Kejadian 1:3` diberi meta `1 suara` + ikon kecil; `Mazmur 23:1` diberi `1 foto · 1 video`.
- [ ] **Step 3:** Screenshot; Expected: semua baris satu baris, angka media sama dengan Task 4.

### Task 6: Penanda media di daftar catatan (`1013`)

**Files:** FigCraft — frame 1013.

- [ ] **Step 1:** Kartu `Kejadian 1:3` footer ditambah chip `1 suara` `#F5F5F5` 10; kartu `Mazmur 23:1` chip `1 foto · 1 video`; kartu tanpa media tidak diberi chip.
- [ ] **Step 2:** Screenshot; Expected: chip tidak mendorong teks keluar kartu, tinggi frame tetap 844.

### Task 7: Sambungkan interaksi

**Files:** FigCraft prototype.

- [ ] **Step 1:** Kartu catatan `Kejadian 1:3` di 1013 → navigate `ed`. `+ Lampiran` di `ed` → openOverlay sheet Lampiran. Chevron/batal di sheet Lampiran → closeOverlay.
- [ ] **Step 2:** `‹` di editor → navigate 1013. `Bagikan paket .zip` (1171) tetap closeOverlay.
- [ ] **Step 3:** Verifikasi `get_node` tiap pemicu; Expected: satu aksi per pemicu, dest benar.

### Task 8: Catat ke spec

- [ ] **Step 1:** Tambahkan id layar baru + ringkasan isi ke Revisi 4.
