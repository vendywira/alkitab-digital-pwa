# Layar Baru (Sorotan, Kelola Tag, Mode Gelap, Audio) Implementation Plan

**Goal:** Empat layar baru dari Revisi 9 + pintu masuknya, memakai ulang komponen yang ada.

**Architecture:** `19 · Sorotan` = duplikat 1013 (mewarisi nav + kartu), `21 · Mode Gelap` = duplikat 443 (mewarisi interaksi baca), `20`/`22` = sheet baru dari nol. Tidak ada komponen ikon baru.

**Tech Stack:** FigCraft MCP: `edit.duplicate`, `node.create`, `node.set`, `node.reorder`, `batch`, `proto.interaction.add`, `screenshot`, `get_node`.

## Global Constraints

- 390×844 layar; sheet `bottomCenter`. Warna navy `#1A237E`, amber `#FFB300`, teks `#212121`, sekunder `#757575`, garis `#E0E0E0`, band `#FFF3C4`.
- Zoom tetap gestur cubit di app asli; prototipe pakai chip `Aa` (FigCraft tak punya pinch).

### Task 1: Onboarding

- [ ] **Step 1:** `Point Text 2` (52) kembali ke `Cubit layar untuk mengubah ukuran huruf`.

### Task 2: `19 · Sorotan`

- [ ] **Step 1:** Duplikat 1013 ke (0,5500); rename.
- [ ] **Step 2:** Hapus `Impor`, ganti judul `Sorotan`, placeholder `Cari sorotan atau ayat`, chip `Kuning/Hijau/Biru`.
- [ ] **Step 3:** Segmented 3×114 (`Catatan`, `Bookmark`, `Sorotan` aktif), tambah segmen sama di 1013 & 1228.
- [ ] **Step 4:** Ganti 4 kartu catatan jadi 3 kartu sorotan (ref + band `#FFF3C4` + footer tanggal).
- [ ] **Step 5:** Screenshot; Expected: 3 segmen muat, kartu tidak terpotong.

### Task 3: `20 · Kelola Tag`

- [ ] **Step 1:** Sheet 390 di (1320,5400): handle, `Kelola Tag`, sub, 4 baris tag + `+ Tag baru` + `Selesai`.
- [ ] **Step 2:** Reorder judul ke atas baris.
- [ ] **Step 3:** `Kelola tag ›` di sheet 17 → openOverlay 20; `Selesai` → closeOverlay.

### Task 4: `21 · Baca — Mode Gelap`

- [ ] **Step 1:** Duplikat 443 ke (440,5500); rename.
- [ ] **Step 2:** bg `#121212`, verse list `#121212`, app bar `#0D1030`, ayat `#E0E0E0`, nomor amber, band `#FFB300` 20%, nav `#1E1E1E`, chip zoom `#1E1E1E`.
- [ ] **Step 3:** Baris `Mode gelap` + toggle di Setelan → 21.

### Task 5: `22 · Audio Pasal`

- [ ] **Step 1:** Sheet di (880,5400): judul, sub, progress, waktu, `-15/play/+15`, `1×`, unduh.
- [ ] **Step 2:** Aksi keempat `Dengar` di 329 (4×84) → openOverlay 22; `×` → closeOverlay.

### Task 6: Audit

- [ ] **Step 1:** Semua tujuan valid, 27/27 frame terjangkau dari 41.
