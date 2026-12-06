# Tag untuk Bookmark & Sorotan di Tab Koleksi

Tanggal: 2026-12-06

## Masalah

Tag hanya terhubung ke catatan (`NoteTags.noteId`). Kartu bookmark dan sorotan
membaca `tagsByNote[verseId]`, yang tidak pernah berisi data, sehingga tag tidak
berfungsi untuk bookmark/sorotan. Tidak ada jalan untuk menerapkan atau membuat
tag dari kartu di tab Koleksi.

## Keputusan

- Tag ayat disimpan per ayat, bukan per jenis item. Bookmark dan sorotan pada
  ayat yang sama berbagi tag yang sama.
- Setiap kartu (catatan, bookmark, sorotan) menampilkan tag-nya dan chip `+ Tag`.
  Chip membuka sheet Kelola Tag untuk item itu, termasuk membuat tag baru.
- Tab Sorotan menampilkan pill warna dan pill tag; keduanya bisa dikombinasikan.
  Tab Bookmark memfilter berdasarkan tag.

## Data

- Tabel baru `VerseTags(verseId INTEGER, tagId INTEGER)`, primary key
  `{verseId, tagId}`. Tanpa foreign key, mengikuti pola `NoteTags`.
- `UserDb.schemaVersion` 7 → 8. Migrasi `from < 8`: `createTable(verseTags)`.
- `UserDb`:
  - `tagsByVerse()` → `Map<int, List<TagRow>>`, pola sama dengan `tagsByNote()`.
  - `setVerseTagLinks(verseId, tagIds)` dalam transaksi: hapus link lama, insert
    yang baru.
- Pembersihan: saat bookmark dihapus (`toggleBookmark` menghasilkan tidak ada
  bookmark) dan ayat tidak punya sorotan, hapus link `VerseTags` ayat itu. Sama
  saat `clearHighlight` dan ayat tidak punya bookmark.

## Store

`HighlightStore`:

- `tagsByVerse` (`ObservableMap<int, List<TagRow>>`), diisi di `load()`.
- `setVerseTags(verseId, tagIds)` → `db.setVerseTagLinks`, lalu `load()`.
- `usedTags` menggabungkan tag catatan dan tag ayat.
- `createTag(name)` yang ada dipakai ulang.

## UI

- `collection_cards.dart`:
  - `NoteCard`, `BookmarkCard`, `HighlightCard` menerima `onTagTap`.
  - Baris tag di bawah isi kartu: `RefTag` per tag + chip `+ Tag` yang bisa
    diketuk.
  - `HighlightCard` menerima `tags` (sekarang belum ada).
- `manage_tags_sheet.dart`:
  - `showManageTagsSheet(context, {noteIds, verseIds})`.
  - Chip tag men-toggle link untuk catatan dan/atau ayat.
  - `Buat` membuat tag lalu menautkannya ke item yang diberikan.
  - Subtitle menyesuaikan jumlah item.
- `notes_screen.dart`:
  - Kartu catatan: `tags = tagsByNote[note.id]`, `onTagTap` → sheet dengan
    `noteIds: [note.id]`.
  - Kartu bookmark: `tags = tagsByVerse[b.verseId]`, `onTagTap` → sheet dengan
    `verseIds: [b.verseId]`.
  - Kartu sorotan: `tags = tagsByVerse[h.verseId]`, `onTagTap` → sheet dengan
    `verseIds: [h.verseId]`.
  - Filter tab Bookmark dan Sorotan memakai `tagsByVerse`.
  - Tab Sorotan: pill warna diikuti pill tag; "Semua" mereset `colorFilter` dan
    `tagFilter`.
- `search_screen.dart`: kartu bookmark memakai `tagsByVerse` (tanpa editor).

## Di luar cakupan

- Tag pada ayat langsung dari layar Baca / Aksi Ayat.
- Sinkronisasi/ekspor tag ayat (mengikuti jalur yang ada bila sudah ada).
- Tag terpisah untuk bookmark vs sorotan pada ayat yang sama.

## Tes

- DB/store: `setVerseTagLinks` menyimpan dan `tagsByVerse` membacanya; pembersihan
  link saat bookmark/sorotan dihapus.
- Widget: chip `+ Tag` di kartu bookmark dan sorotan membuka sheet; memilih tag
  yang ada menampilkannya di kartu; membuat tag baru menautkannya; filter tag
  menyaring daftar.
