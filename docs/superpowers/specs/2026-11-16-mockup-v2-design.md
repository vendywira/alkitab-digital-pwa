# Alkitab PWA Mockup v2 — Design

Tanggal: 2026-11-16
Menggantikan mockup v1 (`Alkitab PWA Mockup`, frame id 2).

## Tujuan

Mockup yang bisa didemokan sebagai prototype klik di FigCraft, untuk pembaca Alkitab awam:
zoom huruf, pilih pasal/ayat, catatan + bookmark, highlight, bagikan.

## Bukan tujuan

- Bukan aplikasi yang berjalan; logika nyata (penyimpanan catatan, share API) tidak dibuat.
- Bukan desain akhir tiap denominasi/terjemahan.

## Batasan

FigCraft hanya punya trigger `onClick`, `onHover`, `onPress`, `onDrag`, `afterDelay`,
`keyPress`. Tidak ada pinch/scale. Maka:

- Mockup memakai **drag** pada chip skala sebagai pengganti cubit.
- Pinch dicatat sebagai perilaku PWA asli; di mockup diberi label "Demo: tarik, bukan cubit".
- Onboarding menjelaskan cubit, jadi pengguna awam tahu gesturnya tanpa tombol.

## Layar

Semua 390×844, background `#F5F5F5`, auto layout vertical, 8-pt grid, teks rata kiri,
font Inter.

1. **Onboarding** — ilustrasi buku sederhana, judul "Selamat datang di Alkitab",
   3 poin: baca per pasal, cubit untuk ubah ukuran huruf, ketuk ayat untuk
   highlight / catatan / bagikan. Tombol `Mulai Membaca` → Baca.
2. **Baca** — app bar `Kejadian 1` + `Pilih` + `⌕`; baris ayat dengan badge nomor;
   ayat 3 ter-highlight `#FFF3C4` + garis kiri 4px `#FFB300`; chip `Aa 100%`
   kanan bawah; bottom nav 5 tab (PL, PB, Cari, Catatan, Setelan) ikon+label.
3. **Pilih Pasal** (overlay 390×620 dari bawah) — tab Perjanjian Lama / Baru,
   grid kitab, grid pasal 1–50, tombol `Buka Kejadian 1` → tutup overlay.
4. **Aksi Ayat** (overlay 390×440) — pratinjau ayat, 4 warna highlight,
   `Bookmark`, `Catatan`, `Bagikan` (WhatsApp, Instagram Story, Salin teks).
5. **Catatan** (overlay 390×440) — textarea catatan ayat + `Simpan`.

## Zoom huruf

Layar Baca dibuat sebagai **component set** 3 varian `Skala=100|125|150`.
Ukuran teks ayat 14 / 17,5 / 21px; judul app bar 18 / 20 / 22px; label nav tetap 11px.
Chip `Aa 100%` di-drag → `changeTo` varian berikutnya dengan smartAnimate.
Satu state skala berlaku untuk seluruh layar (bukan per ayat).

## Interaksi prototype

| Dari | Trigger | Aksi |
|------|---------|------|
| Onboarding `Mulai Membaca` | onClick | navigate → Baca |
| Baca `Pilih` | onClick | openOverlay Pilih Pasal (bottom, screen) |
| Baca ayat | onClick | openOverlay Aksi Ayat |
| Baca chip `Aa` | onDrag | changeTo varian skala berikutnya |
| Pilih Pasal `Buka Kejadian 1` | onClick | closeOverlay |
| Aksi Ayat `Catatan` | onClick | openOverlay Catatan |
| Aksi Ayat `Bagikan` | onClick | openOverlay panel share |
| Overlay latar | onClick | closeOverlay |

## Palet

Primary `#1A237E`, Accent `#FFB300`, Background `#F5F5F5`, Surface `#FFFFFF`,
Text `#212121`, Secondary `#9E9E9E`, Divider `#E0E0E0`,
Highlight `#FFF3C4`, Highlight alt `#C8E6C9` / `#BBDEFB` / `#F8BBD0`.

## Revisi 2.1 — tampilan seperti Alkitab cetak

FigCraft tidak mendukung campuran ukuran font dalam satu text node (`styledRuns`
ditolak), jadi nomor ayat kecil dibuat sebagai teks terpisah di awal tiap blok ayat.

- Tanpa kartu, divider, atau badge bulat. Satu kolom teks 15px, line-height 150%,
  nomor ayat 11px bold navy, baris lanjutan menjorok di bawah teks.
- Perikop: judul 17px bold navy di atas blok ayat (`Allah menciptakan langit dan bumi`).
- Highlight tetap band `#FFF3C4` untuk ayat terpilih.
- Varian skala: ayat 15/17,5/21px, nomor 11/12/14px, perikop 17/19/22px.

## Revisi 2.1 — cari dan rentang

- Overlay `Cari`: input dengan contoh terketik `yoh 3:16-18`, tafsir otomatis
  `Yohanes 3:16–18` + jumlah ayat, chip contoh, tombol `Buka Yohanes 3:16–18`.
- `Aksi Ayat`: kontrol rentang `Ayat − 3 sampai 5 +`, judul `Kejadian 1:3–5`,
  pratinjau gabungan ayat 3–5.
- `Bagikan`: judul `Bagikan Ayat 3–5`, kartu dan teks share memakai rentang.

## Revisi 2.2 — terjemahan dan pilih rentang dua ketuk

- App bar jadi dua baris: `Kejadian 1` + `TB · Terjemahan Baru` (10px `#C5CAE9`).
  Ketuk baris terjemahan → overlay `Terjemahan`.
- Overlay `Terjemahan`: 4 baris (TB terpakai + `Tersedia offline` + centang hijau,
  BIS/NKJV `Unduh · 8/12 MB`, TSI `Mengunduh 45%` + progress bar), catatan
  "bisa dibaca tanpa internet", toggle `Unduh otomatis lewat Wi-Fi`.
- Rentang dipilih dengan dua ketukan: ketuk ayat awal, ketuk ayat akhir; band
  `#FFF3C4` menyambung menutup ayat 3–5. Sheet `Aksi Ayat` menampilkan
  `Kejadian 1:3–5`; hint mengingatkan ketuk ayat lain untuk ubah rentang.
- `Bagikan` punya tautan `Bagikan 1 ayat saja` untuk kembali ke mode per ayat.
- Stepper rentang dihapus (diganti dua ketuk).

## Revisi 2.3 — app bar bersih + pilih ayat dua mode

- App bar: kiri `Kejadian 1` + chevron (ketuk = buka `Pilih Ayat`), kanan chip `TB`.
  Tombol `Pilih` dan ikon `⌕` dihapus dari app bar.
- `Pilih Ayat` (id 240) punya segmented `Jelajahi | Ketik`:
  - Jelajahi: tab Perjanjian Lama/Baru, grid kitab (8), grid pasal 1–50,
    grid ayat 1–31 (ayat 3 terpilih), tombol `Buka Kejadian 1:3`.
  - Ketik (id 622): input `yoh 3:16-18`, tafsir `Yohanes 3:16–18`, chip contoh,
    tombol `Buka Yohanes 3:16–18`. Segmented `Jelajahi` kembali ke 240.
  - Tab nav `Cari` di bottom nav juga membuka 622.
- Chip `TB` di kanan atas membuka overlay `Terjemahan` (id 668).

## Revisi 2.4 — judul pill, jumlah data-driven, latar share

- Chevron `V` telanjang diganti: judul app bar jadi pill `#FFFFFF1A` radius 8,
  padding 4/10, dengan caret kecil 10×6 `#FFFFFFB3`. Affordance dari bentuk pill.
- `Pilih Ayat` menampilkan jumlah nyata: `Pasal · 50`, `Ayat · 31`, dan baris meta
  `Kejadian · 50 pasal · 31 ayat di pasal 1`. Angka mengikuti kitab/pasal terpilih.
- Contoh kitab lain membuktikan jumlah berbeda: `3c · Pilih Ayat — Rut 1` (id 810),
  `Rut · 4 pasal · 22 ayat di pasal 1`, grid pasal 1–4, grid ayat 1–22, tombol
  `Buka Rut 1:1`. Ketuk `Rut` di grid kitab membuka sheet ini; ketuk `Kejadian`
  kembali ke 240; `Buka Rut 1:1` menutup sheet.
- `Bagikan` punya pemilih latar: 4 preset gradient (Navy, Senja, Alam, Gelap) +
  tile `Galeri` untuk foto dari HP; preset aktif ditandai ring `#FFB300` 2px.

## Revisi 3 — belajar bersama (catatan impor/ekspor JSON + bookmark bertag)

**Tujuan.** Catatan pengguna jadi bahan belajar bersama: satu orang mengekspor
catatan sebagai file JSON, orang lain mengimpor dan mendapat konteks yang sama
(ayat + terjemahan + tag).

**Cakupan.** (1) `Catatan Saya`: daftar catatan, filter tag, mode pilih, ekspor.
(2) `Impor Catatan`: pratinjau isi file + konfirmasi. (3) `Bookmark`: daftar ayat
bertag, chip tag, pencarian tag/isi ayat dengan sorotan hasil.

**Bukan cakupan.** Server, akun, sinkronisasi otomatis, impor bookmark, edit
catatan orang lain. Bookmark tetap lokal.

**Pilihan bentuk.** Transport: **file JSON** (dipilih) vs tautan server. File
menang karena aplikasi offline-first dan tidak butuh backend.

**Struktur file.**

```json
{ "format": "alkitab-catatan", "versi": 1, "terjemahan": "TB",
  "pembuat": "Rina", "dibuat": "2026-11-16",
  "catatan": [{ "kitab": "Kejadian", "pasal": 1, "ayat": [3,5],
                "tag": ["penciptaan"], "teks": "Terang pertama…",
                "dibuat": "2026-11-12" }] }
```

Nama file: `alkitab-catatan-rina-2026-11-16.json`.

**Layar.** Nav `Catatan` membuka `Catatan Saya` dengan segmented `Catatan | Bookmark`
(pola sama seperti `Pilih Ayat`).

- `Catatan Saya`: header `Catatan Saya` + `Impor`, kolom cari, chip tag, kartu
  catatan (referensi, kutipan, tag, asal `Dari Rina` untuk hasil impor).
  Tombol `Pilih` masuk mode pilih (checkbox + `Pilih semua`) → bar bawah
  `Ekspor 2 catatan`.
- `Ekspor`: kartu file `Nama file · 3 catatan · ±4 KB`, keterangan `File JSON,
  bisa dibuka tanpa internet`, tujuan `WhatsApp · Drive · Simpan file`, tombol
  `Bagikan file JSON`.
- `Impor`: kartu file terpilih, pratinjau `3 catatan · 2 tag · Kejadian, Mazmur`,
  peringatan `1 catatan sudah ada` (tidak dicentang), tombol `Impor 2 catatan`.
  Setelah impor: baris `Dari Rina` di kartu.
- `Bookmark`: kolom cari `Cari tag atau isi ayat`, chip tag, kartu ayat dengan
  teks ayat + tag; potongan cocok disorot `#FFF3C4` di dalam kartu (bukan band
  ayat). Lembar tambah tag: input + saran tag tersimpan.

**Layar jadi (FigCraft).**

| Layar | id | Isi |
|---|---|---|
| `9 · Catatan Saya` | 1013 | segmented `Catatan\|Bookmark`, cari, chip tag, 4 kartu (1 `Dari Rina` + badge `Impor`), tombol `Pilih` + `Impor` |
| `9a · Catatan Saya — Pilih` | 1087 | checkbox per kartu (2 tercentang), bar `2 dipilih` + `Ekspor 2 catatan`, tombol kanan `Batal` |
| `10 · Ekspor Catatan` | 1171 | kartu `alkitab-catatan-rina-2026-11-16.json` (`File JSON · ±4 KB`, `Bisa dibuka tanpa internet`), tujuan WhatsApp/Drive/Simpan file, `Bagikan file JSON` |
| `11 · Impor Catatan` | 1197 | `3 catatan · 2 tag`, 3 baris centang (2 aktif, `Kejadian 3:16` diberi `Sudah ada`), `Impor 2 catatan`, `Pilih file lain` |
| `9b · Bookmark` | 1228 | segmented dengan Bookmark aktif, cari, chip tag (+`kasih`), 3 kartu ayat bertag + ikon bookmark terisi |
| `9c · Bookmark — Hasil cari` | 1396 | input `terang` + caret, `2 hasil untuk “terang”`, kata cocok dibalut band `#FFF3C4` |

Alur: nav `Catatan` (semua frame baca) → 1013; segmented `Bookmark` → 1228;
segmented `Catatan` → 1013; `Pilih` → 1087; `Batal` → 1013; `Ekspor 2 catatan`
→ overlay 1171; `Impor` → overlay 1197; tombol/tujuan overlay menutup overlay;
tab `PL` di layar baru → 443.

**Batasan FigCraft.** Tidak ada logika file/logika filter: semua status
(terpilih, hasil cari, sorotan) digambar sebagai keadaan terpisah.

## Revisi 4 — editor catatan: gaya teks ringkas + lampiran media, paket zip

**Tujuan.** Catatan cukup kaya untuk dibaca dan dipahami orang lain: ada gaya teks
yang lazim dipakai, bisa melampirkan suara/gambar/video, tersimpan offline, dan
ikut terkirim saat catatan dibagikan.

**Cakupan gaya (ringkas, satu baris toolbar).** Tebal, miring, garis bawah, daftar
butir, kutipan. Tanpa judul berjenjang, checklist, tautan, blok kode.

**Lampiran.** Suara (rekam di aplikasi), foto (galeri), video (galeri). Lampiran
menempel pada alur catatan, di posisi setelah paragraf tempat ia disisipkan —
bukan panel terkumpul — supaya konteks tetap saat dibagikan.

**Penyimpanan.** Semua lampiran disimpan lokal (offline). Editor menampilkan
`Tersimpan offline · 12 MB`. Tidak ada unggah ke server.

**Ekspor/impor.** Paket berubah dari JSON tunggal ke zip:

```unknown
alkitab-catatan-rina-2026-11-16.zip
├─ catatan.json
└─ media/voice-1.m4a, foto-1.jpg, klip-1.mp4
```

`catatan.json` menyimpan teks + gaya per potongan (`runs`) + `lampiran[]`
(`jenis`, `berkas`, `durasi`/`ukuran`, `posisi`). Pratinjau impor menampilkan
`3 catatan · 2 suara · 1 foto · 12 MB`; catatan dengan lampiran diberi penanda.

**Pilihan bentuk.** (a) Editor kaya dengan run bergaya + toolbar satu baris —
dipilih. (b) Sumber markdown + tombol pratinjau — lebih murah, tapi pembaca
novice harus memahami sintaks. (c) Blok terpisah gaya per baris — lebih banyak
ketukan untuk catatan pendek.

**Batasan FigCraft.** Tidak ada `styledRuns`; setiap potongan bergaya digambar
sebagai text node terpisah. Media hanya tiruan visual (tidak memutar suara/video).
Status perekaman dan penyimpanan digambar sebagai keadaan statis.

**Layar baru.** `5b · Catatan — Editor` (toolbar + contoh catatan bergaya + 1 kartu
suara + 1 foto + 1 video di dalam alur), `12 · Lampiran` (sheet: Rekam suara
`0:42`, Foto dari galeri, Video dari galeri). Layar `10 · Ekspor` diperbarui jadi
`.zip` dan `11 · Impor` menampilkan hitungan media.

**Layar jadi (FigCraft).**

| Layar | id | Isi |
|---|---|---|
| `5b · Catatan — Editor` | 1492 | app bar `‹ Catatan · Kejadian 1:3` + `Tersimpan`; toolbar `B I U · • Daftar ❝ + Lampiran`; 3 baris bergaya; kutipan bergaris `#FFB300`; 2 butir; kartu suara `0:42` + foto + video `1:12`; footer `Tersimpan offline · 12 MB · TB` |
| `12 · Lampiran` | 1555 | `Rekam suara` + `Sedang merekam · 0:42` + `Stop`, `Foto dari galeri`, `Video dari galeri`, `Selesai` |
| `10 · Ekspor Paket` | 1171 | `.zip`, `Zip · 12 MB`, `Berisi catatan.json + 3 media`, `2 suara · 1 foto · 1 video`, `Bagikan paket .zip` |
| `11 · Impor Catatan` | 1197 | `3 catatan · 2 suara · 1 foto · 12 MB`; meta per baris `1 suara`, `1 foto`, `1 suara · 1 video` |

Alur: kartu catatan di `9 · Catatan Saya` → editor 1492; `+ Lampiran` → overlay
1555; baris lampiran/`Stop`/`Selesai` menutup overlay; `‹` → 1013.

## Revisi 5 — inventaris frame + alur main

Frame yang dipakai (23 frame di halaman 1), dinomori mengikuti alur main dan
disusun di kanvas per langkah: baris 1 `1–2c`, baris 2 `3a–5`, baris 3 `7–11`,
baris 4 `12–14`, baris 5 `15–17` + `13a`, baris 6 `18`.

| Kelompok | Frame |
|---|---|
| Mulai | `1 · Onboarding` 41 |
| Baca | `2a · Baca 100%` 443, `2b · Baca 125%` 520, `2c · Baca 150%` 571 |
| Pilih ayat | `3a · Pilih Ayat — Jelajahi` 240, `3b · ... Ketik` 622, `3c · ... Rut 1` 810 |
| Aksi | `4 · Aksi Ayat` 329, `5 · Bagikan Ayat` 368, `6 · Terjemahan` 668 |
| Catatan | `7 · Catatan Saya` 1013, `8 · ... Pilih` 1087, `9 · Catatan — Editor` 1492, `10 · Lampiran` 1555 |
| Paket | `11 · Ekspor Paket` 1171, `12 · Impor Catatan` 1197 |
| Bookmark | `13 · Bookmark` 1228, `14 · ... Hasil cari` 1396 |
| Nav baru | `15 · Cari` 1587, `16 · Setelan` 1642 |

Dihapus: `5 · Catatan` (354) — sheet catatan lama, digantikan editor 1492.
Diperbaiki: drag `Aa` tidak lagi menunjuk frame 120 (sudah tidak ada); `Zoom Hint`
tidak lagi membuka Catatan Saya; tab `Catatan` di 520/571 kini membuka 1013;
tombol `Aksi Ayat → Catatan` membuka editor 1492.

Alur main: flow `Alur utama` mulai di frame 41. Tidak ada tujuan interaksi yang
menggantung dan semua 23 frame bisa dicapai dari 41.

## Revisi 6 — nav bawah 4 tab

**Masalah.** `PL`/`PB` adalah filter, bukan tujuan; tidak ada tab `Baca`; `Cari`
menduplikasi pencarian di `Pilih Ayat` dan tiap layar punya kolom cari sendiri;
`Catatan` menyembunyikan `Bookmark`; `Setelan` belum punya layar.

**Keputusan.** Nav bawah jadi 4 tab: **`Baca · Cari · Koleksi · Setelan`**.

| Tab | Tujuan | Isi |
|---|---|---|
| `Baca` | 443 | ayat terakhir dibaca (frame skala tetap 443/520/571) |
| `Cari` | frame baru `15 · Cari` | input global + bagian hasil `Ayat`, `Catatan`, `Bookmark`, potongan cocok disorot `#FFF3C4` |
| `Koleksi` | 1013 | segmented `Catatan \| Bookmark` tetap; 1228/1396 jadi isi tab |
| `Setelan` | frame baru `16 · Setelan` | terjemahan default `TB`, `Unduh offline` → 668, ukuran teks `Aa` 100/125/150, `Tentang` |

`PL`/`PB` hilang dari nav; tetap sebagai tab Perjanjian di dalam `Pilih Ayat` (240).
Tab `Catatan` di layar baca diganti `Koleksi`. Kolom cari di 1013/1228 tetap ada
sebagai filter di dalam layarnya masing-masing.

**Layar jadi.** `15 · Cari` **1587**, `16 · Setelan` **1642**. Semua nav bawah
(443, 520, 571, 1013, 1087, 1228, 1396, 1587, 1642) sudah 4 tab dan tersambung:
`Baca`→443, `Cari`→1587, `Koleksi`→1013, `Setelan`→1642. Di `16 · Setelan`:
`‹`→1013, `Unduhan offline`→overlay 668, chip `100/125/150`→443/520/571.
Chip `Aa` di layar baca juga bisa diketuk (100→125→150→100), bukan hanya digeser.
Semua nav: satu komponen `Tab Bar` (1818) dengan 4 varian `Active = Baca|Cari|Koleksi|Setelan`;
layar memakai instance-nya, jadi spasi/ikon/label tidak bisa berbeda lagi.

Aset ikon juga komponen, dipakai ulang lintas layar (warna/ukuran di-override per
instance): `Ikon / Search` 1977 (5), `Ikon / Bookmark` 1990 (5), `Ikon / Centang`
2003 (4), `Ikon / Caret` 2014 (3), `Ikon / Chevron` 2023 (3), `Ikon / Row Chevron`
2032 (3), `Ikon / Play` 2041 (2), `Ikon / Galeri` 2048 (2). Master di kanvas
x3400; mengganti master langsung mengubah semua layar.
**Bukan cakupan.** Sinkronisasi setelan ke server, riwayat baca lintas perangkat,
pencarian suara.

## Revisi 7 — tandai, hapus, tag

**Masalah.** Tombol `Pilih` di app bar memakan ruang permanen dan menyembunyikan
mode; hapus tidak ada; tag hanya bisa dibaca, tidak bisa ditambah.

**Keputusan.** Mode tandai dipicu dari kartu (tekan lama), `Pilih` dihapus.
Satu item boleh punya banyak tag; satu tag dipakai banyak item.

| Bagian | Perilaku |
|---|---|
| `7 · Catatan Saya` 1013 | tanpa `Pilih`; ketuk kartu = buka editor, geser kecil = mode tandai; ketuk chip tag = sheet `Tag` |
| `8 · Catatan Saya — Pilih` 1087 | bar bawah menggantikan nav: `Ekspor`, `Tag`, `Hapus`; `Batal` di app bar |
| `13a · Bookmark — Pilih` 2175 | versi bookmark dari 1087, kartu dengan centang |
| `17 · Tag` 2076 (overlay) | chip multi-pilih `#penciptaan #janji #doa`, `+ Tag baru`, `Simpan untuk 2 item` |
| `18 · Catatan Dihapus` 2095 | 1013 tanpa 2 kartu + snackbar `2 catatan dihapus · Urungkan` |
| `9 · Editor` 1492 | baris chip tag di bawah toolbar: `#penciptaan #doa + Tag` |

`Hapus` langsung menghapus, lalu snackbar 5 detik untuk mengurungkan; media ikut
terhapus/terpulihkan. Prototipe memakai geser kecil sebagai pemicu karena FigCraft
tidak punya tekan-lama.

**Bukan cakupan.** Sinkron tag ke server, tag per ayat, riwayat hapus permanen.

## Revisi 8 — kejelasan pemakaian pertama

**Masalah.** Fitur baru tidak punya petunjuk: tekan lama tak terlihat, chip tag di
kartu tampak label pasif, empat kotak cari tanpa beda cakupan, 66 kitab hanya bisa
di-scroll, snackbar undo 5 detik terlalu cepat, paket ekspor tak bisa dipratinjau,
dan onboarding masih mengajarkan cubit (padahal zoom = geser chip `Aa`).

**Keputusan.** Semua perbaikan berupa teks/gaya, tanpa layar baru.

| Bagian | Perubahan |
|---|---|
| `1 · Onboarding` 41 | poin 2 `Tekan lama kartu untuk memilih dan mengekspor` menggantikan `Cubit layar…` |
| `7 · Catatan Saya` 1013 | baris bantuan `Tekan lama kartu untuk memilih` di bawah kolom cari; placeholder `Cari catatan & tag` |
| `13 · Bookmark` 1228 | placeholder `Cari bookmark & tag` |
| `3a · Pilih Ayat` 240 | ~~kolom `Cari kitab`~~ dicabut di Revisi 10 |
| Kartu catatan/bookmark | chip tag diberi fill `#E7E9F7` + label navy, sama dengan baris tag di editor |
| `18 · Catatan Dihapus` 2095 | snackbar punya garis sisa waktu amber 3px di tepi bawah |
| `11 · Ekspor Paket` 1171 | tidak diubah — sudah memuat `2 catatan terpilih`, `Zip · 12 MB`, `Berisi catatan.json + 4 media`, dan `2 suara · 1 foto · 1 video` |

**Bukan cakupan.** Riwayat baca, sorotan tersimpan, kelola tag, mode gelap, audio pasal.

## Revisi 9 — sorotan, kelola tag, mode gelap, audio

**Masalah.** Sorotan hanya bisa dibuat dari sheet 329 dan tidak pernah bisa dilihat lagi;
tag hanya bisa ditambah, tidak dikelola; tidak ada mode gelap; audio pasal tidak ada
walau ikon `Play` sudah dipakai di kartu catatan.

**Keputusan.** Empat layar baru, semuanya memakai komponen/ikon yang sudah ada
(tidak ada komponen ikon baru; `Play` digambar ulang sebagai vektor di tombolnya
karena override fill pada instance tidak berlaku).

| Frame | Jenis | Isi |
|---|---|---|
| `19 · Sorotan` 2275 | layar, nav Koleksi | segmented `Catatan \| Bookmark \| Sorotan`, cari `Cari sorotan atau ayat`, chip warna `Semua/Kuning/Hijau/Biru`, 3 kartu (ref + ayat di band `#FFF3C4` + `disorot <tanggal>`) |
| `20 · Kelola Tag` 2379 | overlay | `4 tag · dipakai 9 catatan & 3 bookmark`, baris `#tag · N item ›`, `+ Tag baru`, `Selesai` |
| `21 · Baca — Mode Gelap` 2430 | layar, nav Baca | 443 dengan bg `#121212`, teks `#E0E0E0`, nomor ayat amber, band sorotan `#FFB300` 20%, nav `#1E1E1E` |
| `22 · Audio Pasal` 2403 | overlay | `Kejadian 1 · TB · 8:45`, progress, `-15 / play / +15`, `1×`, `Unduh audio · 4,2 MB` |

Pintu masuk: `Sorotan` = segmen ketiga di 1013/1228; `Kelola tag ›` di sheet 17 (2076);
`Mode gelap` = baris baru di Setelan 1642 (toggle); `Dengar` = aksi keempat di sheet 329.

**Bukan cakupan.** Riwayat baca (butuh konsep penyimpanan), kontrol kecepatan audio,
pengaturan warna sorotan per pengguna.

## Revisi 10 — Jelajahi vs Ketik

**Masalah.** Setelah kolom `Cari kitab` masuk, tab `Jelajahi` juga punya pencarian,
sehingga dua tab itu sama-sama mencari. Pengguna tidak tahu kapan pakai yang mana.

**Keputusan.** Satu tab = satu niat. Pencarian hanya di `Ketik`.

| Tab | Niat | Isi |
|---|---|---|
| `Jelajahi` 240 / 810 | menelusuri | `Book Meta`, tab `PL/PB`, grid kitab → pasal → ayat, tombol `Buka …` |
| `Ketik` 622 | mencari cepat | satu kolom input untuk kitab, pasal, ayat, atau rentang; `Parsed Ref` + jumlah ayat; teks bantu `Ketik kitab, pasal, lalu ayat atau rentang ayat.`; contoh chip `Kej 1:1`, `Mzm 23:1-6`, `Yoh 3:16`, `Kej 1:1-5` |

**Keputusan (revisi 10b).** Tab tetap ada, tapi hanya di satu tempat. `Ketik` bukan
tab sejajar — ia anak dari `Jelajahi`, jadi sheet-nya tidak punya tab.

| Bagian | Perilaku |
|---|---|
| `3a` 240 / `3c` 810 | segmented `Jelajahi · Ketik`; `Jelajahi` aktif; ketuk `Ketik` → sheet 622 |
| `3b` 622 | tanpa segmented; header `‹ Ketik Ayat` + `×`; kolom input, `Parsed Ref` + jumlah ayat, teks bantu, chip contoh, `Buka …` |
| Balik | `‹` dan `×` menutup sheet → kembali ke `Jelajahi` |

`Cari kitab` dihapus dari 240 dan 810. `Book Meta` dikembalikan di 240 supaya kedua
state Jelajahi sama. Tinggi sheet 840 / 576 / 265, tidak ada yang melebihi 844.

**Bukan cakupan.** Satu kolom gabungan (ketik = filter grid); pencarian nama kitab
dengan toleransi salah tulis. Varian satu kolom sudah dicoba di 2494/2699 dan dibuang
setelah dibandingkan — tab tetap dipakai.

## Revisi 11 — sumber foto & video

**Masalah.** Sheet `10 · Lampiran` (1555) hanya menawarkan `Foto dari galeri` dan
`Video dari galeri`, padahal kamera adalah jalur pertama yang dicari orang di HP.

**Keputusan.** Baris `Foto` dan `Video` tidak lagi menampilkan chip sumber. Ketuk baris
→ popup pilih sumber. Dua baris popup, satu per jenis media.

| Frame | Baris | Tujuan |
|---|---|---|
| `10 · Lampiran` 1555 | `Foto` (ikon kamera), `Video` (ikon kamera video) | `23` / `24` |
| `23 · Sumber Foto` 2763 | `Kamera` (ikon kamera), `Galeri` (ikon galeri) | ambil / pilih foto |
| `24 · Sumber Video` 2798 | `Galeri` (ikon galeri), `Rekam video` (ikon kamera video) | pilih / rekam video |

Chip inline dibuang: dua chip per baris membuat label `Galeri` muncul dua kali dan
baris jadi sesak. Popup membuat satu keputusan per layar dan memberi ruang ikon.
Baris Lampiran mendapat chevron `›`; baris popup 62px (target ketuk penuh), `Batal`
kembali ke Lampiran lewat `swapOverlay`. `Kamera`/`Galeri` menutup overlay karena
aplikasi asli langsung membuka kamera atau pemilih file. Tinggi 1555 = 378,
23/24 = 304.

**Bukan cakupan.** Izin kamera/mikrofon, batas ukuran video, kompresi.

## Yang diserahkan ke builder

Jumlah ayat per layar, teks lorem Indonesia, ikon (pakai glyph sederhana),
dan apakah onboarding dibuat 1 langkah atau 3 langkah.
