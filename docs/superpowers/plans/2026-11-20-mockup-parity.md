# Rencana: samakan UI dengan mockup FigCraft

Target: 25 frame `alkitab-pwa-mockup.figcraft` direproduksi setia nilai
(padding, font, radius, warna), tanpa menghilangkan fungsi yang sudah ada.

## Prinsip
- Semua nilai visual baru masuk `lib/app/theme/tokens.dart`. Tidak ada
  `Color(0x...)` / ukuran font di layar.
- Widget bersama di `lib/shared/widgets/` dipakai ulang; layar tinggal merakit.
- Store & DB tidak berubah. Hanya `ReaderScreen` memakai `openChapter` dan
  pemilih referensi.
- Fungsi yang tidak punya padanan visual di mockup (ganti pasal) dipindah ke
  gestur geser kiri/kanan di daftar ayat.

## Token tambahan
`surfaceAlt #E9E9E9`, `borderSoft #F0F0F0`, `danger #B00020`, `dangerSoft
#FDECEA`, `success #2E7D32`, `importText #5D4037`, `darkChip #1E1E1E`,
`radius4/6/10/14/16`, ukuran font 9–28, `sheetGap 12`, `cardGap 12`.

## Widget bersama
1. `AppTopBar` — 56 px navy, judul 16 bold, leading `‹`, aksi kanan.
2. `AppBottomNav` — 80 px, border atas, ikon 20, label 11, aktif bold navy.
3. `SheetShell` — handle 40×4, judul 16 bold + `×`, padding 16, gap 12.
4. `AppButton` — 48/44 px, radius 12, navy, label 14 bold.
5. `SurfaceCard` — putih, radius 12, border `#E0E0E0`, padding 12/16.
6. `ModeTabs` — track `#E9E9E9` radius 10, item radius 8 putih.
7. `FilterPill` — radius 16, tinggi 27, terpilih navy.
8. `SearchField` — tinggi 40, radius 12, ikon 16.
9. `IconBadge` — 36×36 radius 8 `#E7E9F7`.
10. `RefChip` — label tag radius 6/8.

## Layar
| Frame | File | Catatan |
|---|---|---|
| 1 Onboarding | onboarding_screen | hero 342×200, 3 baris poin, CTA navy |
| 2a/b/c/21 Baca | reader_screen, verse_row | breadcrumb, perikop, baris ayat, zoom row 100px |
| 3a/3b/3c Pilih Ayat | reference_picker_sheet | mode tabs, grid kitab 4 kolom, grid pasal/ayat 34px |
| 4 Aksi Ayat | action_sheet | preview abu, 4 swatch 40px, 4 tombol aksi |
| 5 Bagikan | share_sheet | kartu gradien 220×183, 5 latar, 3 kanal |
| 6 Terjemahan | translation_sheet | kode bulat, status, Unduh, progress, toggle |
| 7/8 Catatan | notes_screen, note_card | mode tabs, search, tag, kartu, bar pilih |
| 13/13a/14 Bookmark | notes_screen, bookmark_card | kartu ref + ayat + tag |
| 19 Sorotan | notes_screen, highlight_card | band warna sesuai swatch |
| 9 Editor | note_editor_screen | toolbar 48px, tag row, kartu putih isi |
| 10 Lampiran | attachment_sheet, media_source_sheets | rekam/stop, foto, video |
| 11 Ekspor | export_sheet | file card, tujuan, tombol |
| 12 Impor | import_sheet | preview, daftar centang, tombol |
| 15 Cari | search_screen | 3 seksi, sorot kata cocok |
| 16 Setelan | settings_screen | satu kartu 6 baris |
| 23/24 Sumber | media_source_sheets | kamera/galeri, galeri/rekam |
| unduhan/sinkron/audio/video | layar yang ada | gaya sama (tanpa frame) |

## Verifikasi
`dart analyze lib` bersih, `flutter test` lulus, `flutter build web
--release --pwa-strategy=offline-first`, dan screenshot manual 4 tab utama.
