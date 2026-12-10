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

  late final _$rangeStartAtom = Atom(
    name: '_BibleStore.rangeStart',
    context: context,
  );

  @override
  int get rangeStart {
    _$rangeStartAtom.reportRead();
    return super.rangeStart;
  }

  @override
  set rangeStart(int value) {
    _$rangeStartAtom.reportWrite(value, super.rangeStart, () {
      super.rangeStart = value;
    });
  }

  late final _$rangeEndAtom = Atom(
    name: '_BibleStore.rangeEnd',
    context: context,
  );

  @override
  int get rangeEnd {
    _$rangeEndAtom.reportRead();
    return super.rangeEnd;
  }

  @override
  set rangeEnd(int value) {
    _$rangeEndAtom.reportWrite(value, super.rangeEnd, () {
      super.rangeEnd = value;
    });
  }

  late final _$focusVerseAtom = Atom(
    name: '_BibleStore.focusVerse',
    context: context,
  );

  @override
  int get focusVerse {
    _$focusVerseAtom.reportRead();
    return super.focusVerse;
  }

  @override
  set focusVerse(int value) {
    _$focusVerseAtom.reportWrite(value, super.focusVerse, () {
      super.focusVerse = value;
    });
  }

  late final _$focusChapterAtom = Atom(
    name: '_BibleStore.focusChapter',
    context: context,
  );

  @override
  int get focusChapter {
    _$focusChapterAtom.reportRead();
    return super.focusChapter;
  }

  @override
  set focusChapter(int value) {
    _$focusChapterAtom.reportWrite(value, super.focusChapter, () {
      super.focusChapter = value;
    });
  }

  late final _$focusBookIdAtom = Atom(
    name: '_BibleStore.focusBookId',
    context: context,
  );

  @override
  int get focusBookId {
    _$focusBookIdAtom.reportRead();
    return super.focusBookId;
  }

  @override
  set focusBookId(int value) {
    _$focusBookIdAtom.reportWrite(value, super.focusBookId, () {
      super.focusBookId = value;
    });
  }

  late final _$focusTokenAtom = Atom(
    name: '_BibleStore.focusToken',
    context: context,
  );

  @override
  int get focusToken {
    _$focusTokenAtom.reportRead();
    return super.focusToken;
  }

  @override
  set focusToken(int value) {
    _$focusTokenAtom.reportWrite(value, super.focusToken, () {
      super.focusToken = value;
    });
  }

  late final _$multiSelectAtom = Atom(
    name: '_BibleStore.multiSelect',
    context: context,
  );

  @override
  bool get multiSelect {
    _$multiSelectAtom.reportRead();
    return super.multiSelect;
  }

  @override
  set multiSelect(bool value) {
    _$multiSelectAtom.reportWrite(value, super.multiSelect, () {
      super.multiSelect = value;
    });
  }

  late final _$selectionAnchorAtom = Atom(
    name: '_BibleStore.selectionAnchor',
    context: context,
  );

  @override
  int get selectionAnchor {
    _$selectionAnchorAtom.reportRead();
    return super.selectionAnchor;
  }

  @override
  set selectionAnchor(int value) {
    _$selectionAnchorAtom.reportWrite(value, super.selectionAnchor, () {
      super.selectionAnchor = value;
    });
  }

  late final _$selectionBookIdAtom = Atom(
    name: '_BibleStore.selectionBookId',
    context: context,
  );

  @override
  int get selectionBookId {
    _$selectionBookIdAtom.reportRead();
    return super.selectionBookId;
  }

  @override
  set selectionBookId(int value) {
    _$selectionBookIdAtom.reportWrite(value, super.selectionBookId, () {
      super.selectionBookId = value;
    });
  }

  late final _$selectionChapterAtom = Atom(
    name: '_BibleStore.selectionChapter',
    context: context,
  );

  @override
  int get selectionChapter {
    _$selectionChapterAtom.reportRead();
    return super.selectionChapter;
  }

  @override
  set selectionChapter(int value) {
    _$selectionChapterAtom.reportWrite(value, super.selectionChapter, () {
      super.selectionChapter = value;
    });
  }

  late final _$appendingAtom = Atom(
    name: '_BibleStore.appending',
    context: context,
  );

  @override
  bool get appending {
    _$appendingAtom.reportRead();
    return super.appending;
  }

  @override
  set appending(bool value) {
    _$appendingAtom.reportWrite(value, super.appending, () {
      super.appending = value;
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

  late final _$swapContentAsyncAction = AsyncAction(
    '_BibleStore.swapContent',
    context: context,
  );

  @override
  Future<void> swapContent(ContentDb newDb) {
    return _$swapContentAsyncAction.run(() => super.swapContent(newDb));
  }

  late final _$openAsyncAction = AsyncAction(
    '_BibleStore.open',
    context: context,
  );

  @override
  Future<void> open(int newBookId, int newChapter) {
    return _$openAsyncAction.run(() => super.open(newBookId, newChapter));
  }

  late final _$openChapterAsyncAction = AsyncAction(
    '_BibleStore.openChapter',
    context: context,
  );

  @override
  Future<void> openChapter(int delta) {
    return _$openChapterAsyncAction.run(() => super.openChapter(delta));
  }

  late final _$appendNextChapterAsyncAction = AsyncAction(
    '_BibleStore.appendNextChapter',
    context: context,
  );

  @override
  Future<bool> appendNextChapter() {
    return _$appendNextChapterAsyncAction.run(() => super.appendNextChapter());
  }

  late final _$prependPreviousChapterAsyncAction = AsyncAction(
    '_BibleStore.prependPreviousChapter',
    context: context,
  );

  @override
  Future<bool> prependPreviousChapter() {
    return _$prependPreviousChapterAsyncAction.run(
      () => super.prependPreviousChapter(),
    );
  }

  late final _$openVerseAsyncAction = AsyncAction(
    '_BibleStore.openVerse',
    context: context,
  );

  @override
  Future<void> openVerse(
    int newBookId,
    int newChapter,
    int verse, {
    int? endVerse,
  }) {
    return _$openVerseAsyncAction.run(
      () => super.openVerse(newBookId, newChapter, verse, endVerse: endVerse),
    );
  }

  late final _$reopenAtAsyncAction = AsyncAction(
    '_BibleStore.reopenAt',
    context: context,
  );

  @override
  Future<void> reopenAt(int bookId, int chapter, int verse) {
    return _$reopenAtAsyncAction.run(
      () => super.reopenAt(bookId, chapter, verse),
    );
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

  late final _$_BibleStoreActionController = ActionController(
    name: '_BibleStore',
    context: context,
  );

  @override
  void showChapter(int newBookId, int newChapter) {
    final _$actionInfo = _$_BibleStoreActionController.startAction(
      name: '_BibleStore.showChapter',
    );
    try {
      return super.showChapter(newBookId, newChapter);
    } finally {
      _$_BibleStoreActionController.endAction(_$actionInfo);
    }
  }

  @override
  void extendSelection(int verse, {int? bookId, int? chapter}) {
    final _$actionInfo = _$_BibleStoreActionController.startAction(
      name: '_BibleStore.extendSelection',
    );
    try {
      return super.extendSelection(verse, bookId: bookId, chapter: chapter);
    } finally {
      _$_BibleStoreActionController.endAction(_$actionInfo);
    }
  }

  @override
  void clearSelection() {
    final _$actionInfo = _$_BibleStoreActionController.startAction(
      name: '_BibleStore.clearSelection',
    );
    try {
      return super.clearSelection();
    } finally {
      _$_BibleStoreActionController.endAction(_$actionInfo);
    }
  }

  @override
  void _focusOn(int verse) {
    final _$actionInfo = _$_BibleStoreActionController.startAction(
      name: '_BibleStore._focusOn',
    );
    try {
      return super._focusOn(verse);
    } finally {
      _$_BibleStoreActionController.endAction(_$actionInfo);
    }
  }

  @override
  String toString() {
    return '''
isLoading: ${isLoading},
error: ${error},
bookId: ${bookId},
chapter: ${chapter},
translation: ${translation},
rangeStart: ${rangeStart},
rangeEnd: ${rangeEnd},
focusVerse: ${focusVerse},
focusChapter: ${focusChapter},
focusBookId: ${focusBookId},
focusToken: ${focusToken},
multiSelect: ${multiSelect},
selectionAnchor: ${selectionAnchor},
selectionBookId: ${selectionBookId},
selectionChapter: ${selectionChapter},
appending: ${appending}
    ''';
  }
}
