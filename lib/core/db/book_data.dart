/// 66 kitab dengan jumlah pasal (urutan kanonik).
const List<({int order, String name, String testament, int chapters})>
canonBooks = [
  (order: 1, name: 'Kejadian', testament: 'PL', chapters: 50),
  (order: 2, name: 'Keluaran', testament: 'PL', chapters: 40),
  (order: 3, name: 'Imamat', testament: 'PL', chapters: 27),
  (order: 4, name: 'Bilangan', testament: 'PL', chapters: 36),
  (order: 5, name: 'Ulangan', testament: 'PL', chapters: 34),
  (order: 6, name: 'Yosua', testament: 'PL', chapters: 24),
  (order: 7, name: 'Hakim', testament: 'PL', chapters: 21),
  (order: 8, name: 'Rut', testament: 'PL', chapters: 4),
  (order: 9, name: '1 Samuel', testament: 'PL', chapters: 31),
  (order: 10, name: '2 Samuel', testament: 'PL', chapters: 24),
  (order: 11, name: '1 Raja-raja', testament: 'PL', chapters: 22),
  (order: 12, name: '2 Raja-raja', testament: 'PL', chapters: 25),
  (order: 13, name: '1 Tawarikh', testament: 'PL', chapters: 29),
  (order: 14, name: '2 Tawarikh', testament: 'PL', chapters: 36),
  (order: 15, name: 'Ezra', testament: 'PL', chapters: 10),
  (order: 16, name: 'Nehemia', testament: 'PL', chapters: 13),
  (order: 17, name: 'Ester', testament: 'PL', chapters: 10),
  (order: 18, name: 'Ayub', testament: 'PL', chapters: 42),
  (order: 19, name: 'Mazmur', testament: 'PL', chapters: 150),
  (order: 20, name: 'Amsal', testament: 'PL', chapters: 31),
  (order: 21, name: 'Pengkhotbah', testament: 'PL', chapters: 12),
  (order: 22, name: 'Kidung Agung', testament: 'PL', chapters: 8),
  (order: 23, name: 'Yesaya', testament: 'PL', chapters: 66),
  (order: 24, name: 'Yeremia', testament: 'PL', chapters: 52),
  (order: 25, name: 'Ratapan', testament: 'PL', chapters: 5),
  (order: 26, name: 'Yehezkiel', testament: 'PL', chapters: 48),
  (order: 27, name: 'Daniel', testament: 'PL', chapters: 12),
  (order: 28, name: 'Hosea', testament: 'PL', chapters: 14),
  (order: 29, name: 'Yoel', testament: 'PL', chapters: 3),
  (order: 30, name: 'Amos', testament: 'PL', chapters: 9),
  (order: 31, name: 'Obaja', testament: 'PL', chapters: 1),
  (order: 32, name: 'Yunus', testament: 'PL', chapters: 4),
  (order: 33, name: 'Mikha', testament: 'PL', chapters: 7),
  (order: 34, name: 'Nahum', testament: 'PL', chapters: 3),
  (order: 35, name: 'Habakuk', testament: 'PL', chapters: 3),
  (order: 36, name: 'Zefanya', testament: 'PL', chapters: 3),
  (order: 37, name: 'Hagai', testament: 'PL', chapters: 2),
  (order: 38, name: 'Zakharia', testament: 'PL', chapters: 14),
  (order: 39, name: 'Maleakhi', testament: 'PL', chapters: 4),
  (order: 40, name: 'Matius', testament: 'PB', chapters: 28),
  (order: 41, name: 'Markus', testament: 'PB', chapters: 16),
  (order: 42, name: 'Lukas', testament: 'PB', chapters: 24),
  (order: 43, name: 'Yohanes', testament: 'PB', chapters: 21),
  (order: 44, name: 'Kisah Para Rasul', testament: 'PB', chapters: 28),
  (order: 45, name: 'Roma', testament: 'PB', chapters: 16),
  (order: 46, name: '1 Korintus', testament: 'PB', chapters: 16),
  (order: 47, name: '2 Korintus', testament: 'PB', chapters: 13),
  (order: 48, name: 'Galatia', testament: 'PB', chapters: 6),
  (order: 49, name: 'Efesus', testament: 'PB', chapters: 6),
  (order: 50, name: 'Filipi', testament: 'PB', chapters: 4),
  (order: 51, name: 'Kolose', testament: 'PB', chapters: 4),
  (order: 52, name: '1 Tesalonika', testament: 'PB', chapters: 5),
  (order: 53, name: '2 Tesalonika', testament: 'PB', chapters: 3),
  (order: 54, name: '1 Timotius', testament: 'PB', chapters: 6),
  (order: 55, name: '2 Timotius', testament: 'PB', chapters: 4),
  (order: 56, name: 'Titus', testament: 'PB', chapters: 3),
  (order: 57, name: 'Filemon', testament: 'PB', chapters: 1),
  (order: 58, name: 'Ibrani', testament: 'PB', chapters: 13),
  (order: 59, name: 'Yakobus', testament: 'PB', chapters: 5),
  (order: 60, name: '1 Petrus', testament: 'PB', chapters: 5),
  (order: 61, name: '2 Petrus', testament: 'PB', chapters: 3),
  (order: 62, name: '1 Yohanes', testament: 'PB', chapters: 5),
  (order: 63, name: '2 Yohanes', testament: 'PB', chapters: 1),
  (order: 64, name: '3 Yohanes', testament: 'PB', chapters: 1),
  (order: 65, name: 'Yudas', testament: 'PB', chapters: 1),
  (order: 66, name: 'Wahyu', testament: 'PB', chapters: 22),
];

/// Slug kitab untuk tautan berbagi. Harus sama dengan `BOOK_CODES` di
/// `alkitab-api/app.py` (huruf kecil).
const List<String> canonBookSlugs = [
  'kej', 'kel', 'ima', 'bil', 'ula', 'yos', 'hak', 'rut', '1sa', '2sa',
  '1ra', '2ra', '1ta', '2ta', 'ezr', 'neh', 'est', 'ayb', 'mzm', 'ams',
  'pkh', 'kid', 'yes', 'yer', 'rat', 'yeh', 'dan', 'hos', 'yoe', 'amo',
  'oba', 'yun', 'mik', 'nah', 'hab', 'zef', 'hag', 'zak', 'mal', 'mat',
  'mrk', 'luk', 'yoh', 'kis', 'rom', '1ko', '2ko', 'gal', 'efe', 'flp',
  'kol', '1te', '2te', '1ti', '2ti', 'tit', 'flm', 'ibr', 'yak', '1pt',
  '2pt', '1yo', '2yo', '3yo', 'yud', 'why',
];

/// Nomor kitab dari slug (`mzm` → 19), atau `null`.
int? bookOrderFromSlug(String slug) {
  final index = canonBookSlugs.indexOf(slug.toLowerCase());
  return index < 0 ? null : index + 1;
}

/// Slug kitab dari nomor kanonik, atau `null` bila di luar 1–66.
String? bookSlugOf(int order) =>
    order >= 1 && order <= canonBookSlugs.length
    ? canonBookSlugs[order - 1]
    : null;
