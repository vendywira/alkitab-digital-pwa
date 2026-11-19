// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'bible_store.dart';

// **************************************************************************
// StoreGenerator
// **************************************************************************

// ignore_for_file: non_constant_identifier_names, unnecessary_brace_in_string_interps, unnecessary_lambdas, prefer_expression_function_bodies, lines_longer_than_80_chars, avoid_as, avoid_annotating_with_dynamic, no_leading_underscores_for_local_identifiers

mixin _$BibleStore on _BibleStore, Store {
  late final _$isLoadingAtom = Atom(
    name: '_BibleStore.isLoading',
    context: context,
  );

  @override
  bool get isLoading {
    _$isLoadingAtom.reportRead();
    return super.isLoading;
  }

  @override
  set isLoading(bool value) {
    _$isLoadingAtom.reportWrite(value, super.isLoading, () {
      super.isLoading = value;
    });
  }

  late final _$errorAtom = Atom(name: '_BibleStore.error', context: context);

  @override
  String? get error {
    _$errorAtom.reportRead();
    return super.error;
  }

  @override
  set error(String? value) {
    _$errorAtom.reportWrite(value, super.error, () {
      super.error = value;
    });
  }

  late final _$bookIdAtom = Atom(name: '_BibleStore.bookId', context: context);

  @override
  int get bookId {
    _$bookIdAtom.reportRead();
    return super.bookId;
  }

  @override
  set bookId(int value) {
    _$bookIdAtom.reportWrite(value, super.bookId, () {
      super.bookId = value;
    });
  }

  late final _$chapterAtom = Atom(
    name: '_BibleStore.chapter',
    context: context,
  );

  @override
  int get chapter {
    _$chapterAtom.reportRead();
    return super.chapter;
  }

  @override
  set chapter(int value) {
    _$chapterAtom.reportWrite(value, super.chapter, () {
      super.chapter = value;
    });
  }

  late final _$translationAtom = Atom(
    name: '_BibleStore.translation',
    context: context,
  );

  @override
  String get translation {
    _$translationAtom.reportRead();
    return super.translation;
  }

  @override
  set translation(String value) {
    _$translationAtom.reportWrite(value, super.translation, () {
      super.translation = value;
    });
  }

  late final _$loadAsyncAction = AsyncAction(
    '_BibleStore.load',
    context: context,
  );

  @override
  Future<void> load() {
    return _$loadAsyncAction.run(() => super.load());
  }

  late final _$openAsyncAction = AsyncAction(
    '_BibleStore.open',
    context: context,
  );

  @override
  Future<void> open(int newBookId, int newChapter) {
    return _$openAsyncAction.run(() => super.open(newBookId, newChapter));
  }

  late final _$_loadVersesAsyncAction = AsyncAction(
    '_BibleStore._loadVerses',
    context: context,
  );

  @override
  Future<void> _loadVerses() {
    return _$_loadVersesAsyncAction.run(() => super._loadVerses());
  }

  late final _$searchAsyncAction = AsyncAction(
    '_BibleStore.search',
    context: context,
  );

  @override
  Future<void> search(String query) {
    return _$searchAsyncAction.run(() => super.search(query));
  }

  late final _$openReferenceAsyncAction = AsyncAction(
    '_BibleStore.openReference',
    context: context,
  );

  @override
  Future<void> openReference(VerseRef ref) {
    return _$openReferenceAsyncAction.run(() => super.openReference(ref));
  }

  @override
  String toString() {
    return '''
isLoading: ${isLoading},
error: ${error},
bookId: ${bookId},
chapter: ${chapter},
translation: ${translation}
    ''';
  }
}
