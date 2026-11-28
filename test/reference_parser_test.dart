import 'package:alkitab_pwa/core/parser/book_aliases.dart';
import 'package:alkitab_pwa/core/parser/reference_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses range', () {
    final r = parseReference('yoh 3:16-18')!;
    expect(r.bookQuery, 'yoh');
    expect(r.chapter, 3);
    expect(r.startVerse, 16);
    expect(r.endVerse, 18);
  });

  test('parses single verse', () {
    final r = parseReference('Kej 1:1')!;
    expect(r.bookQuery, 'kej');
    expect(r.chapter, 1);
    expect(r.startVerse, 1);
    expect(r.endVerse, 1);
  });

  test('chapter only means whole chapter', () {
    final r = parseReference('mzm 23')!;
    expect(r.chapter, 23);
    expect(r.startVerse, 1);
    expect(r.endVerse, 0);
  });

  test('handles numbered book', () {
    final r = parseReference('1kor 13:4-7')!;
    expect(r.bookQuery, '1kor');
    expect(r.chapter, 13);
    expect(r.endVerse, 7);
  });

  test('rejects junk and reversed range', () {
    expect(parseReference('hello'), isNull);
    expect(parseReference(''), isNull);
    expect(parseReference('yoh 3:18-16'), isNull);
    expect(parseReference('yoh 3:0'), isNull);
  });

  test('resolves aliases', () {
    expect(resolveBookName('yoh'), 'Yohanes');
    expect(resolveBookName('mzm'), 'Mazmur');
    expect(resolveBookName('1kor'), '1 Korintus');
    expect(resolveBookName('nope'), isNull);
  });

  test('accepts full book names', () {
    expect(resolveBookName('Mazmur'), 'Mazmur');
    expect(parseReference('Mazmur 23')!.chapter, 23);
    expect(parseReference('Yohanes 3:16')!.startVerse, 16);
    final raja = parseReference('1 Raja-raja 3:5')!;
    expect(resolveBookName(raja.bookQuery), '1 Raja-raja');
    expect(raja.startVerse, 5);
  });

  test('suggests books from partial name or alias', () {
    List<String> names(String q) => [for (final h in bookQueryHits(q)) h.name];
    expect(names('yoh').first, 'Yohanes');
    expect(names('yoh'), contains('1 Yohanes'));
    expect(names('kej'), ['Kejadian']);
    expect(names('1k').first, '1 Korintus');
    expect(names('mzm'), ['Mazmur']);
    expect(names('ps'), ['Mazmur']);
    expect(names('sam'), ['1 Samuel', '2 Samuel']);
    expect(names('zzz'), isEmpty);

    // Angka terakhir dibaca sebagai pasal, tanpa menghalangi ketik ayat.
    expect(bookQueryHits('samuel 2').map((h) => h.chapter), [2, 2]);
    expect(completeBookQuery('samuel', '1 Samuel'), '1 Samuel ');
    expect(completeBookQuery('samuel 2', '1 Samuel'), '1 Samuel 2');
  });

  test('nama kitab saja default ke pasal 1 ayat 1', () {
    final yoh = parseReferenceOrBook('Yohanes')!;
    expect(yoh.chapter, 1);
    expect(yoh.startVerse, 1);
    expect(yoh.endVerse, 1);
    expect(parseReferenceOrBook('yoh 3:16')!.startVerse, 16);
    expect(parseReferenceOrBook('samuel'), null);
  });

  test('formats references', () {
    expect(formatReference('Yohanes', 3, 16, 18), 'Yohanes 3:16–18');
    expect(formatReference('Kejadian', 1, 1, 1), 'Kejadian 1:1');
    expect(formatReference('Mazmur', 23, 1, 0), 'Mazmur 23');
  });
}
