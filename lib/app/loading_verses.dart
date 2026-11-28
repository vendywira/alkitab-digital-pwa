/// Ayat untuk layar loading. Daftar ini juga ditulis di `web/index.html`
/// (`verses` pada script splash) — jaga keduanya tetap sama.
class LoadingVerse {
  const LoadingVerse(this.text, this.reference);

  final String text;
  final String reference;
}

const loadingVerses = <LoadingVerse>[
  LoadingVerse(
    'Firman-Mu itu pelita bagi kakiku dan terang bagi jalanku.',
    'Mazmur 119:105',
  ),
  LoadingVerse(
    'Segala perkara dapat kutanggung di dalam Dia yang memberi kekuatan kepadaku.',
    'Filipi 4:13',
  ),
  LoadingVerse(
    'TUHAN adalah gembalaku, takkan kekurangan aku.',
    'Mazmur 23:1',
  ),
  LoadingVerse(
    'Percayalah kepada TUHAN dengan segenap hatimu, dan janganlah bersandar kepada pengertianmu sendiri.',
    'Amsal 3:5',
  ),
  LoadingVerse(
    'Allah itu bagi kita tempat perlindungan dan kekuatan, sebagai penolong dalam kesesakan sangat terbukti.',
    'Mazmur 46:2',
  ),
  LoadingVerse(
    'Karena begitu besar kasih Allah akan dunia ini, sehingga Ia telah mengaruniakan Anak-Nya yang tunggal.',
    'Yohanes 3:16',
  ),
];
