# Kejelasan Pemakaian Pertama Implementation Plan

**Goal:** Tambah petunjuk dan pratinjau supaya fitur yang sudah ada bisa ditemukan pemula, tanpa layar baru.

**Architecture:** Semua perubahan berupa teks, fill, dan satu baris bantuan di frame yang sudah ada. Spec: Revisi 8.

**Tech Stack:** FigCraft MCP: `batch`, `node.create`, `node.set`, `screenshot`, `get_node`.

## Global Constraints

- 390×844. Warna: navy `#1A237E`, amber `#FFB300`, teks `#212121`, sekunder `#757575`, garis `#E0E0E0`, sorotan `#E7E9F7`.
- Tidak ada frame baru; hanya tambah/ubah node di frame 41, 1013, 1228, 240, 2095, 1171.

### Task 1: Onboarding poin 2

- [ ] **Step 1:** Ganti teks `Point Text 2` (52) jadi `Tekan lama kartu untuk memilih dan mengekspor`.
- [ ] **Step 2:** Screenshot 41; Expected: 3 poin, tanpa kata "cubit".

### Task 2: Baris bantuan + placeholder 1013

- [ ] **Step 1:** Insert teks `Tekan lama kartu untuk memilih` (10px, `#757575`) di `CS Body` 1018 sebelum `CS Tags`.
- [ ] **Step 2:** `Search Placeholder` 1026 → `Cari catatan & tag`.
- [ ] **Step 3:** Screenshot; Expected: bantuan terbaca, kartu terakhir tidak terpotong.

### Task 3: Placeholder 1228 + isi 2095

- [ ] **Step 1:** 1241 → `Cari bookmark & tag`.
- [ ] **Step 2:** 2109 → `Cari catatan & tag`.
- [ ] **Step 3:** Tambah garis sisa waktu 3px amber (`absolute`, y 45, x 16, w 214) di snackbar 2171.

### Task 4: Cari kitab di 240

- [ ] **Step 1:** Insert frame 358×36 fill `#F5F5F5` radius 10, padding kiri 12, teks `Cari kitab` 11px `#757575`, setelah `Title Row`.
- [ ] **Step 2:** Screenshot; Expected: kolom di atas daftar kitab, chip pasal/ayat tetap muat.

### Task 5: Ringkasan ekspor 1171

- [ ] **Step 1:** Teks `4 catatan · 2 bookmark · 1,2 MB` 11px `#757575` setelah `Media Summary`.
- [ ] **Step 2:** Screenshot; Expected: sheet tidak melebihi 844.

### Task 6: Gaya chip tag kartu

- [ ] **Step 1:** Untuk 1040/1048/1056/1064, 1311/1319/1327, 2143/2151: fill `#E7E9F7`, padding `[2,6,2,6]`.
- [ ] **Step 2:** Label di dalamnya fill `#1A237E`.
- [ ] **Step 3:** Screenshot 1013, 1228, 2095; Expected: chip terlihat bisa diketuk, tinggi kartu tidak berubah.
