import 'package:drift/drift.dart';

import '../utils/verse_id.dart';
import 'book_data.dart';
import 'content_db.dart';

/// Data contoh instalasi (pengganti ZIP saat backend belum tersedia).
/// Potongan pendek, bukan teks TB penuh.
const Map<int, Map<int, List<String>>> seedVerses = {
  1: {
    1: [
      'Pada mulanya Allah menciptakan langit dan bumi.',
      'Bumi itu belum berbentuk dan kosong; gelap gulita menutupi samudera raya, '
          'dan Roh Allah melayang-layang di atas permukaan air.',
      'Berfirmanlah Allah: “Jadilah terang.” Lalu terang itu jadi.',
      'Allah melihat bahwa terang itu baik, lalu dipisahkan-Nyalah terang itu dari gelap.',
      'Allah menamai terang itu siang, dan gelap itu malam. Jadilah petang dan pagi, '
          'itulah hari pertama.',
    ],
  },
  8: {
    1: [
      'Pada zaman para hakim memerintah ada kelaparan di tanah Israel. Lalu pergilah '
          'seorang laki-laki dari Betlehem-Yehuda ke daerah Moab.',
      'Nama orang itu ialah Elimelekh, nama isterinya Naomi, dan nama kedua anaknya '
          'Mahlon dan Kilyon.',
      'Mereka tinggal di sana kira-kira sepuluh tahun lamanya.',
    ],
  },
  19: {
    23: [
      'Tuhan adalah gembalaku, takkan kekurangan aku.',
      'Ia membaringkan aku di padang rumput yang hijau, Ia membimbing aku ke air '
          'yang tenang.',
      'Ia menyegarkan jiwaku. Ia menuntun aku di jalan yang benar oleh karena nama-Nya.',
    ],
  },
  43: {
    3: [
      'Karena begitu besar kasih Allah akan dunia ini, Ia telah mengaruniakan Anak-Nya '
          'yang tunggal, supaya setiap orang yang percaya kepada-Nya tidak binasa, '
          'melainkan beroleh hidup yang kekal.',
      'Sebab Allah mengutus Anak-Nya ke dalam dunia bukan untuk menghakimi dunia, '
          'melainkan untuk menyelamatkannya.',
      'Barangsiapa percaya kepada-Nya, ia tidak akan dihukum; barangsiapa tidak percaya, '
          'ia sudah dihukum.',
    ],
  },
};

/// Judul perikop contoh, sejajar [`seedVerses`]. Null = ayat tanpa perikop.
const Map<int, Map<int, String>> seedPericopes = {
  1: {1: 'Allah Menciptakan Langit dan Bumi serta Isinya'},
  8: {1: 'Elimelekh Pindah ke Moab'},
  19: {23: 'TUHAN, Gembalaku yang Baik'},
  43: {3: 'Percakapan dengan Nikodemus'},
};

class SeedService {
  /// Menulis DB konten saat instalasi. Setelah ini koneksi dibuka read-only.
  static Future<void> seedContent(ContentDb db) async {
    await db.transaction(() async {
      await db
          .into(db.translations)
          .insert(
            TranslationsCompanion.insert(
              id: 'tb',
              name: 'Terjemahan Baru',
              abbreviation: 'TB',
              language: 'id',
              version: 1,
              lastUpdated: Value(DateTime.now().toUtc().toIso8601String()),
            ),
            mode: InsertMode.insertOrReplace,
          );

      for (final b in canonBooks) {
        await db
            .into(db.books)
            .insert(
              BooksCompanion.insert(
                id: Value(b.order),
                name: b.name,
                testament: b.testament,
                orderNo: b.order,
                chapterCount: b.chapters,
              ),
              mode: InsertMode.insertOrReplace,
            );
      }

      for (final book in seedVerses.entries) {
        final order = book.key;
        for (final chapter in book.value.entries) {
          for (var i = 0; i < chapter.value.length; i++) {
            final number = i + 1;
            await db
                .into(db.verses)
                .insert(
                  VersesCompanion.insert(
                    id: Value(verseId(order, chapter.key, number)),
                    bookId: order,
                    chapter: chapter.key,
                    verse: number,
                    verseText: chapter.value[i],
                    pericope: Value(seedPericopes[order]?[chapter.key]),
                  ),
                  mode: InsertMode.insertOrReplace,
                );
          }
        }
      }
    });

    // Indeks FTS5 dibangun setelah transaksi utama agar tidak merusak
    // konsistensi DB (external content table).
    await db.customStatement(
      'CREATE VIRTUAL TABLE IF NOT EXISTS verses_fts '
      'USING fts5(text, pericope, content=\'verses\', content_rowid=\'id\')',
    );
    await db.customStatement(
      "INSERT INTO verses_fts(rowid, text, pericope) "
      "SELECT id, text, COALESCE(pericope, '') FROM verses",
    );
  }
}
