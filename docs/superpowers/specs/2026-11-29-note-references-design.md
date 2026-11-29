# Desain: Catatan Bebas + Blok Referensi Firman

Tanggal: 2026-11-29
Status: menunggu review

## Tujuan

- Catatan bisa dibuat dari tab Catatan tanpa memilih ayat.
- Satu catatan bisa berisi banyak referensi firman; teks ayat tampil di dalam
  catatan dan bisa diketuk untuk membuka `/baca` di ayat/rentang tersebut.
- Catatan lama tetap tampil sama: ayat lamanya otomatis menjadi referensi
  pertama.
- Judul catatan opsional; bila kosong, tampilan memakai label referensi
  pertama.

## Bukan tujuan

- Referensi berupa link inline di tengah kalimat (editor tetap berbasis teks).
- Menghapus kolom `notes.verse_id` (dipakai untuk kompatibilitas ekspor lama).
- Mengubah cara lampiran media disimpan/ditempatkan.

## Model data

Kolom `notes.verse_id` tetap ada:

- `0` = catatan bebas (tanpa ayat utama). Catatan baru dari tab Catatan.
- `> 0` = catatan lama atau catatan yang dibuat dari ayat di reader.

Tabel baru:

```dart
@DataClassName('NoteReferenceRow')
class NoteReferences extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get noteId => integer()();
  IntColumn get startVerseId => integer()();
  IntColumn get endVerseId => integer().nullable()();
  // Offset teks; null = tampil di akhir catatan.
  IntColumn get position => integer().nullable()();
}
```

Schema `UserDb` naik ke 5. Migrasi:

- `m.createTable(noteReferences)`.
- Untuk setiap catatan dengan `verse_id > 0`, sisipkan satu baris referensi
  (`start = verse_id`, `end = ref_end_verse_id`, `position = 0`) agar catatan
  lama langsung tampil dengan blok referensi.
- `verse_id`/`ref_end_verse_id` tidak diubah.

API `UserDb`:

- `referencesOf(noteId)`
- `allNoteReferences()`
- `saveReferences(noteId, List<NoteReferencesCompanion>)` — hapus lalu insert,
  pola sama dengan `saveAttachments`.

## UI

### Editor catatan

- Header tidak lagi menampilkan pill ayat utama. Judul layar: "Catatan".
- Tombol baru di app bar (ikon buku, tooltip "Sisipkan ayat"), hanya saat mode
  edit. Membuka pemilih referensi yang sudah ada (`_ReferenceSheet`).
- Referensi disisipkan sebagai blok pada posisi kursor/segmen dengan aturan
  yang sama seperti lampiran (offset baris). Bisa lebih dari satu.
- Blok referensi menampilkan label (mis. "Filipi 4:13–15") dan teks ayat dari
  `ContentDb`; di mode edit ada tombol hapus.
- Catatan baru dari reader (`/catatan/baru?verseId=...`) otomatis menambah blok
  referensi untuk ayat tersebut.
- Judul kosong diperbolehkan.

### Mode baca

- Blok referensi tampil sebagai kartu kutipan (label + teks ayat).
- Ketuk blok → `bible.open(bookId, chapter)`, set `rangeStart`/`rangeEnd`, lalu
  `context.go('/baca')` — sama seperti alur bookmark.

### Tab Catatan

- Action "+" di app bar membuka `/catatan/baru` tanpa `verseId`.
- Kartu catatan menampilkan:
  - judul, atau label referensi pertama, atau "Catatan tanpa judul";
  - label referensi sebagai keterangan;
  - jumlah referensi bila lebih dari satu.
- Pencarian mencocokkan judul, isi, tag, dan label referensi.

### Judul default

Helper `noteDisplayTitle(NoteRow note, List<NoteReferenceRow> refs)`:

1. `note.title.trim()` bila tidak kosong;
2. label referensi pertama bila ada;
3. `'Catatan tanpa judul'`.

Judul tidak diubah di DB; hanya tampilan.

## Store

`HighlightStore`:

- `referencesByNote: ObservableMap<int, List<NoteReferenceRow>>`, diisi di
  `load()` dari `allNoteReferences()`.
- `verseLabels` juga mencakup id referensi (bukan hanya `note.verseId`).
- Undo hapus catatan ikut menyimpan/mengembalikan referensi.
- Helper label & judul default dipakai kartu catatan dan pencarian.

## Ekspor / impor ZIP

Ekspor per catatan menambah:

```json
"references": [
  {"start_verse_id": 4400413, "end_verse_id": null, "position": 0}
]
```

- `verse_id` / `ref_end_verse_id` tetap dikirim untuk kompatibilitas.
- Impor: bila `references` ada, pulihkan baris-barisnya. Bila tidak ada tetapi
  `verse_id > 0`, buat satu referensi di posisi 0 (ZIP lama).
- Syarat impor catatan: `body`, `title`, `attachments`, atau `references`
  tidak kosong (catatan yang hanya berisi referensi tetap masuk).
- Dedupe tetap memakai `imported_from`.

## File yang disentuh

- `lib/core/db/user_db.dart` (+ regenerasi `user_db.g.dart`)
- `lib/features/reader/highlight_store.dart` (+ regenerasi)
- `lib/features/notes/note_editor_screen.dart`
- `lib/features/notes/notes_screen.dart`
- `lib/shared/widgets/collection_cards.dart` (`NoteCard`)
- `lib/core/services/package_service.dart`
- `lib/app/routes/router.dart` (default `verseId` 0)
- Test: `test/notes_flow_test.dart`, `test/audio_store_test.dart` tidak berubah,
  tambah test referensi.

## Pengujian

- Simpan catatan `verse_id = 0` dengan dua referensi; `referencesOf`
  mengembalikan dua baris; store memuat `referencesByNote`.
- Ekspor lalu impor: referensi pulih; ZIP lama (tanpa `references`) memakai
  `verse_id` sebagai satu referensi.
- Impor catatan berisi referensi saja (tanpa teks/lampiran) menghasilkan 1.
- Widget: editor menampilkan aksi "Sisipkan ayat"; blok referensi tampil dengan
  label dan teks ayat.
- `flutter test`, `dart analyze`, `flutter build web --release` harus hijau.

## Risiko

- Migrasi v5 menyentuh data di semua perangkat; seeding referensi dijalankan
  sekali. Bila gagal di tengah, drift membatalkan transaksi migrasi.
- `verse_id = 0` harus dijaga di semua lookup label (jangan tampilkan "Ayat 0").
- Blok referensi dan lampiran memakai ruang offset yang sama; urutan blok
  mengikuti posisi, lalu id.
