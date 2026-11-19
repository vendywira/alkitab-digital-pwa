# Alkitab PWA Mockup — Design Document

## 1. Ringkasan

Mockup aplikasi Alkitab berbasis PWA yang dirender sebagai frame di FigCraft Desktop.
Agen AI (via OpenCode MCP) memanipulasi layer desain, perubahan terlihat live di jendela FigCraft.

**Mockup ini adalah desain visual**, bukan aplikasi HTML yang berjalan di browser.

---

## 2. Spesifikasi Frame

| Properti | Nilai |
|----------|-------|
| Nama Frame | `Alkitab PWA Mockup` |
| Ukuran | 390 × 844 px (iPhone 14) |
| Layout | Auto Layout: Vertical, gap 0 |
| Background | `#f5f5f5` |
| Clip content | true |

---

## 3. Komponen

### 3.1 Top App Bar
- Height: 56px
- Background: `#1a237e`
- Text: "Kejadian 1" — putih, bold, 18px
- Alignment: center vertical, left padding 16px

### 3.2 Verse List (Scrollable)
- Fill container (mengisi antara App Bar dan Tab Bar)
- Setiap item ayat:
  - **Number badge**: circle 28×28, fill `#ffb300`, corner radius 14, text putih bold 12px
  - **Verse text**: 2–3 baris lorem ipsum bahasa Indonesia, font 14px, color `#212121`
  - **Divider**: 1px, color `#e0e0e0`
  - Padding item: horizontal 16px, vertical 12px
  - Layout item: horizontal, gap 12px
- Jumlah item mockup: 5 ayat

### 3.3 Bottom Tab Bar
- Height: 80px
- Background: putih, top border 1px `#e0e0e0`
- Layout: horizontal, spaceEvenly, padding vertical 8px
- 4 tab item (layout vertical, gap 4, align center):
  1. `PL` — active, color `#ffb300`
  2. `PB` — color `#9e9e9e`
  3. `Search` — color `#9e9e9e`
  4. `Settings` — color `#9e9e9e`

---

## 4. Palet Warna

| Token | Hex | Penggunaan |
|-------|-----|------------|
| Primary | `#1a237e` | App Bar |
| Accent | `#ffb300` | Badge, active tab |
| Background | `#f5f5f5` | Frame background |
| Surface | `#ffffff` | Tab Bar |
| Text Primary | `#212121` | Ayat |
| Text Secondary | `#9e9e9e` | Inactive tab |
| Divider | `#e0e0e0` | Garis pemisah |

---

## 5. Catatan

- Mockup dibuat sebagai frame di FigCraft, bukan halaman web yang di-render browser.
- File HTML/CSS (jika ada) hanya referensi struktur untuk implementasi nanti.
