// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'highlight_store.dart';

// **************************************************************************
// StoreGenerator
// **************************************************************************

// ignore_for_file: non_constant_identifier_names, unnecessary_brace_in_string_interps, unnecessary_lambdas, prefer_expression_function_bodies, lines_longer_than_80_chars, avoid_as, avoid_annotating_with_dynamic, no_leading_underscores_for_local_identifiers

mixin _$HighlightStore on _HighlightStore, Store {
  late final _$isLoadingAtom = Atom(
    name: '_HighlightStore.isLoading',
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

  late final _$errorAtom = Atom(
    name: '_HighlightStore.error',
    context: context,
  );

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

  late final _$loadAsyncAction = AsyncAction(
    '_HighlightStore.load',
    context: context,
  );

  @override
  Future<void> load({Map<int, String>? bookNames}) {
    return _$loadAsyncAction.run(() => super.load(bookNames: bookNames));
  }

  late final _$swapContentAsyncAction = AsyncAction(
    '_HighlightStore.swapContent',
    context: context,
  );

  @override
  Future<void> swapContent(ContentDb newContent) {
    return _$swapContentAsyncAction.run(() => super.swapContent(newContent));
  }

  late final _$_reloadVerseMarksAsyncAction = AsyncAction(
    '_HighlightStore._reloadVerseMarks',
    context: context,
  );

  @override
  Future<void> _reloadVerseMarks() {
    return _$_reloadVerseMarksAsyncAction.run(() => super._reloadVerseMarks());
  }

  late final _$saveNoteAsyncAction = AsyncAction(
    '_HighlightStore.saveNote',
    context: context,
  );

  @override
  Future<void> saveNote({
    int? id,
    required int verseId,
    required String body,
    String title = '',
    int? refEndVerseId,
    List<int> tagIds = const [],
  }) {
    return _$saveNoteAsyncAction.run(
      () => super.saveNote(
        id: id,
        verseId: verseId,
        body: body,
        title: title,
        refEndVerseId: refEndVerseId,
        tagIds: tagIds,
      ),
    );
  }

  late final _$toggleBookmarkAsyncAction = AsyncAction(
    '_HighlightStore.toggleBookmark',
    context: context,
  );

  @override
  Future<void> toggleBookmark(int verseId, {int? endVerseId}) {
    return _$toggleBookmarkAsyncAction.run(
      () => super.toggleBookmark(verseId, endVerseId: endVerseId),
    );
  }

  late final _$setHighlightAsyncAction = AsyncAction(
    '_HighlightStore.setHighlight',
    context: context,
  );

  @override
  Future<void> setHighlight(int verseId, String? color) {
    return _$setHighlightAsyncAction.run(
      () => super.setHighlight(verseId, color),
    );
  }

  late final _$setHighlightsAsyncAction = AsyncAction(
    '_HighlightStore.setHighlights',
    context: context,
  );

  @override
  Future<void> setHighlights(List<int> verseIds, String? color) {
    return _$setHighlightsAsyncAction.run(
      () => super.setHighlights(verseIds, color),
    );
  }

  late final _$setTagAsyncAction = AsyncAction(
    '_HighlightStore.setTag',
    context: context,
  );

  @override
  Future<void> setTag(int noteId, List<int> tagIds) {
    return _$setTagAsyncAction.run(() => super.setTag(noteId, tagIds));
  }

  late final _$setVerseTagsAsyncAction = AsyncAction(
    '_HighlightStore.setVerseTags',
    context: context,
  );

  @override
  Future<void> setVerseTags(int verseId, List<int> tagIds) {
    return _$setVerseTagsAsyncAction.run(
      () => super.setVerseTags(verseId, tagIds),
    );
  }

  late final _$createTagAsyncAction = AsyncAction(
    '_HighlightStore.createTag',
    context: context,
  );

  @override
  Future<int> createTag(String name) {
    return _$createTagAsyncAction.run(() => super.createTag(name));
  }

  late final _$deleteSelectedAsyncAction = AsyncAction(
    '_HighlightStore.deleteSelected',
    context: context,
  );

  @override
  Future<void> deleteSelected() {
    return _$deleteSelectedAsyncAction.run(() => super.deleteSelected());
  }

  late final _$undoDeleteAsyncAction = AsyncAction(
    '_HighlightStore.undoDelete',
    context: context,
  );

  @override
  Future<void> undoDelete() {
    return _$undoDeleteAsyncAction.run(() => super.undoDelete());
  }

  late final _$deleteSelectedBookmarksAsyncAction = AsyncAction(
    '_HighlightStore.deleteSelectedBookmarks',
    context: context,
  );

  @override
  Future<void> deleteSelectedBookmarks() {
    return _$deleteSelectedBookmarksAsyncAction.run(
      () => super.deleteSelectedBookmarks(),
    );
  }

  late final _$undoDeleteBookmarksAsyncAction = AsyncAction(
    '_HighlightStore.undoDeleteBookmarks',
    context: context,
  );

  @override
  Future<void> undoDeleteBookmarks() {
    return _$undoDeleteBookmarksAsyncAction.run(
      () => super.undoDeleteBookmarks(),
    );
  }

  late final _$deleteSelectedHighlightsAsyncAction = AsyncAction(
    '_HighlightStore.deleteSelectedHighlights',
    context: context,
  );

  @override
  Future<void> deleteSelectedHighlights() {
    return _$deleteSelectedHighlightsAsyncAction.run(
      () => super.deleteSelectedHighlights(),
    );
  }

  late final _$undoDeleteHighlightsAsyncAction = AsyncAction(
    '_HighlightStore.undoDeleteHighlights',
    context: context,
  );

  @override
  Future<void> undoDeleteHighlights() {
    return _$undoDeleteHighlightsAsyncAction.run(
      () => super.undoDeleteHighlights(),
    );
  }

  late final _$_HighlightStoreActionController = ActionController(
    name: '_HighlightStore',
    context: context,
  );

  @override
  void toggleSelect(int noteId) {
    final _$actionInfo = _$_HighlightStoreActionController.startAction(
      name: '_HighlightStore.toggleSelect',
    );
    try {
      return super.toggleSelect(noteId);
    } finally {
      _$_HighlightStoreActionController.endAction(_$actionInfo);
    }
  }

  @override
  void toggleBookmarkSelect(int verseId) {
    final _$actionInfo = _$_HighlightStoreActionController.startAction(
      name: '_HighlightStore.toggleBookmarkSelect',
    );
    try {
      return super.toggleBookmarkSelect(verseId);
    } finally {
      _$_HighlightStoreActionController.endAction(_$actionInfo);
    }
  }

  @override
  void toggleHighlightSelect(int verseId) {
    final _$actionInfo = _$_HighlightStoreActionController.startAction(
      name: '_HighlightStore.toggleHighlightSelect',
    );
    try {
      return super.toggleHighlightSelect(verseId);
    } finally {
      _$_HighlightStoreActionController.endAction(_$actionInfo);
    }
  }

  @override
  void selectAllNotes(Iterable<int> ids) {
    final _$actionInfo = _$_HighlightStoreActionController.startAction(
      name: '_HighlightStore.selectAllNotes',
    );
    try {
      return super.selectAllNotes(ids);
    } finally {
      _$_HighlightStoreActionController.endAction(_$actionInfo);
    }
  }

  @override
  void selectAllBookmarks(Iterable<int> ids) {
    final _$actionInfo = _$_HighlightStoreActionController.startAction(
      name: '_HighlightStore.selectAllBookmarks',
    );
    try {
      return super.selectAllBookmarks(ids);
    } finally {
      _$_HighlightStoreActionController.endAction(_$actionInfo);
    }
  }

  @override
  void selectAllHighlights(Iterable<int> ids) {
    final _$actionInfo = _$_HighlightStoreActionController.startAction(
      name: '_HighlightStore.selectAllHighlights',
    );
    try {
      return super.selectAllHighlights(ids);
    } finally {
      _$_HighlightStoreActionController.endAction(_$actionInfo);
    }
  }

  @override
  void clearSelection() {
    final _$actionInfo = _$_HighlightStoreActionController.startAction(
      name: '_HighlightStore.clearSelection',
    );
    try {
      return super.clearSelection();
    } finally {
      _$_HighlightStoreActionController.endAction(_$actionInfo);
    }
  }

  @override
  String toString() {
    return '''
isLoading: ${isLoading},
error: ${error}
    ''';
  }
}
