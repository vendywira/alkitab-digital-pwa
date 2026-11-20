import '../db/book_data.dart';

/// Alias kitab Indonesia + Inggris. Kunci huruf kecil tanpa spasi.
const Map<String, String> bookAliases = {
  'kej': 'Kejadian',
  'gen': 'Kejadian',
  'genesis': 'Kejadian',
  'kel': 'Keluaran',
  'exo': 'Keluaran',
  'exodus': 'Keluaran',
  'im': 'Imamat',
  'lev': 'Imamat',
  'imamat': 'Imamat',
  'bil': 'Bilangan',
  'num': 'Bilangan',
  'ul': 'Ulangan',
  'deu': 'Ulangan',
  'yos': 'Yosua',
  'jos': 'Yosua',
  'hak': 'Hakim',
  'jdg': 'Hakim',
  'rut': 'Rut',
  'rth': 'Rut',
  '1sam': '1 Samuel',
  '2sam': '2 Samuel',
  '1raj': '1 Raja-raja',
  '2raj': '2 Raja-raja',
  '1taw': '1 Tawarikh',
  '2taw': '2 Tawarikh',
  'ezr': 'Ezra',
  'neh': 'Nehemia',
  'est': 'Ester',
  'ayb': 'Ayub',
  'job': 'Ayub',
  'mzm': 'Mazmur',
  'psa': 'Mazmur',
  'ps': 'Mazmur',
  'ams': 'Amsal',
  'pkh': 'Pengkhotbah',
  'kid': 'Kidung Agung',
  'yes': 'Yesaya',
  'yer': 'Yeremia',
  'rat': 'Ratapan',
  'yeh': 'Yehezkiel',
  'dan': 'Daniel',
  'hos': 'Hosea',
  'yoe': 'Yoel',
  'amo': 'Amos',
  'ob': 'Obaja',
  'yjn': 'Yunus',
  'mik': 'Mikha',
  'nah': 'Nahum',
  'hab': 'Habakuk',
  'zef': 'Zefanya',
  'hag': 'Hagai',
  'zak': 'Zakharia',
  'mal': 'Maleakhi',
  'mat': 'Matius',
  'mrk': 'Markus',
  'luk': 'Lukas',
  'yoh': 'Yohanes',
  'joh': 'Yohanes',
  'kis': 'Kisah Para Rasul',
  'act': 'Kisah Para Rasul',
  'rom': 'Roma',
  '1kor': '1 Korintus',
  '2kor': '2 Korintus',
  'gal': 'Galatia',
  'ef': 'Efesus',
  'flp': 'Filipi',
  'kol': 'Kolose',
  '1tes': '1 Tesalonika',
  '2tes': '2 Tesalonika',
  '1tim': '1 Timotius',
  '2tim': '2 Timotius',
  'tit': 'Titus',
  'flm': 'Filemon',
  'ibr': 'Ibrani',
  'yak': 'Yakobus',
  '1ptr': '1 Petrus',
  '2ptr': '2 Petrus',
  '1yoh': '1 Yohanes',
  '2yoh': '2 Yohanes',
  '3yoh': '3 Yohanes',
  'yud': 'Yudas',
  'why': 'Wahyu',
  'rev': 'Wahyu',
};

/// Saran nama kitab untuk input bertahap (mis. `yoh` → Yohanes), urut kanonik.
List<String> bookSuggestions(String query, {int limit = 6}) {
  final key = query.toLowerCase().replaceAll(RegExp(r'[\s.]'), '');
  if (key.isEmpty) return const [];
  final names = <String>{};
  for (final book in canonBooks) {
    final name = book.name.toLowerCase().replaceAll(RegExp(r'[\s.]'), '');
    final aliasHit = bookAliases.entries.any(
      (e) => e.value == book.name && e.key.startsWith(key),
    );
    if (name.startsWith(key) || aliasHit) names.add(book.name);
    if (names.length >= limit) break;
  }
  return names.toList();
}
