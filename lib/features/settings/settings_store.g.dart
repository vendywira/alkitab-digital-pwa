// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'settings_store.dart';

// **************************************************************************
// StoreGenerator
// **************************************************************************

// ignore_for_file: non_constant_identifier_names, unnecessary_brace_in_string_interps, unnecessary_lambdas, prefer_expression_function_bodies, lines_longer_than_80_chars, avoid_as, avoid_annotating_with_dynamic, no_leading_underscores_for_local_identifiers

mixin _$SettingsStore on _SettingsStore, Store {
  Computed<int>? _$zoomPercentComputed;

  @override
  int get zoomPercent => (_$zoomPercentComputed ??= Computed<int>(
    () => super.zoomPercent,
    name: '_SettingsStore.zoomPercent',
  )).value;

  late final _$darkModeAtom = Atom(
    name: '_SettingsStore.darkMode',
    context: context,
  );

  @override
  bool get darkMode {
    _$darkModeAtom.reportRead();
    return super.darkMode;
  }

  @override
  set darkMode(bool value) {
    _$darkModeAtom.reportWrite(value, super.darkMode, () {
      super.darkMode = value;
    });
  }

  late final _$textScaleAtom = Atom(
    name: '_SettingsStore.textScale',
    context: context,
  );

  @override
  double get textScale {
    _$textScaleAtom.reportRead();
    return super.textScale;
  }

  @override
  set textScale(double value) {
    _$textScaleAtom.reportWrite(value, super.textScale, () {
      super.textScale = value;
    });
  }

  late final _$translationAtom = Atom(
    name: '_SettingsStore.translation',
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

  late final _$autoDownloadAtom = Atom(
    name: '_SettingsStore.autoDownload',
    context: context,
  );

  @override
  bool get autoDownload {
    _$autoDownloadAtom.reportRead();
    return super.autoDownload;
  }

  @override
  set autoDownload(bool value) {
    _$autoDownloadAtom.reportWrite(value, super.autoDownload, () {
      super.autoDownload = value;
    });
  }

  late final _$lastReadBookIdAtom = Atom(
    name: '_SettingsStore.lastReadBookId',
    context: context,
  );

  @override
  int get lastReadBookId {
    _$lastReadBookIdAtom.reportRead();
    return super.lastReadBookId;
  }

  @override
  set lastReadBookId(int value) {
    _$lastReadBookIdAtom.reportWrite(value, super.lastReadBookId, () {
      super.lastReadBookId = value;
    });
  }

  late final _$lastReadChapterAtom = Atom(
    name: '_SettingsStore.lastReadChapter',
    context: context,
  );

  @override
  int get lastReadChapter {
    _$lastReadChapterAtom.reportRead();
    return super.lastReadChapter;
  }

  @override
  set lastReadChapter(int value) {
    _$lastReadChapterAtom.reportWrite(value, super.lastReadChapter, () {
      super.lastReadChapter = value;
    });
  }

  late final _$lastReadVerseAtom = Atom(
    name: '_SettingsStore.lastReadVerse',
    context: context,
  );

  @override
  int get lastReadVerse {
    _$lastReadVerseAtom.reportRead();
    return super.lastReadVerse;
  }

  @override
  set lastReadVerse(int value) {
    _$lastReadVerseAtom.reportWrite(value, super.lastReadVerse, () {
      super.lastReadVerse = value;
    });
  }

  late final _$setDarkModeAsyncAction = AsyncAction(
    '_SettingsStore.setDarkMode',
    context: context,
  );

  @override
  Future<void> setDarkMode(bool value) {
    return _$setDarkModeAsyncAction.run(() => super.setDarkMode(value));
  }

  late final _$commitTextScaleAsyncAction = AsyncAction(
    '_SettingsStore.commitTextScale',
    context: context,
  );

  @override
  Future<void> commitTextScale() {
    return _$commitTextScaleAsyncAction.run(() => super.commitTextScale());
  }

  late final _$setTextScaleAsyncAction = AsyncAction(
    '_SettingsStore.setTextScale',
    context: context,
  );

  @override
  Future<void> setTextScale(double value) {
    return _$setTextScaleAsyncAction.run(() => super.setTextScale(value));
  }

  late final _$cycleZoomAsyncAction = AsyncAction(
    '_SettingsStore.cycleZoom',
    context: context,
  );

  @override
  Future<void> cycleZoom() {
    return _$cycleZoomAsyncAction.run(() => super.cycleZoom());
  }

  late final _$setTranslationAsyncAction = AsyncAction(
    '_SettingsStore.setTranslation',
    context: context,
  );

  @override
  Future<void> setTranslation(String value) {
    return _$setTranslationAsyncAction.run(() => super.setTranslation(value));
  }

  late final _$setAutoDownloadAsyncAction = AsyncAction(
    '_SettingsStore.setAutoDownload',
    context: context,
  );

  @override
  Future<void> setAutoDownload(bool value) {
    return _$setAutoDownloadAsyncAction.run(() => super.setAutoDownload(value));
  }

  late final _$saveReadingPositionAsyncAction = AsyncAction(
    '_SettingsStore.saveReadingPosition',
    context: context,
  );

  @override
  Future<void> saveReadingPosition(int bookId, int chapter, int verse) {
    return _$saveReadingPositionAsyncAction.run(
      () => super.saveReadingPosition(bookId, chapter, verse),
    );
  }

  late final _$_SettingsStoreActionController = ActionController(
    name: '_SettingsStore',
    context: context,
  );

  @override
  void load() {
    final _$actionInfo = _$_SettingsStoreActionController.startAction(
      name: '_SettingsStore.load',
    );
    try {
      return super.load();
    } finally {
      _$_SettingsStoreActionController.endAction(_$actionInfo);
    }
  }

  @override
  void previewTextScale(double value) {
    final _$actionInfo = _$_SettingsStoreActionController.startAction(
      name: '_SettingsStore.previewTextScale',
    );
    try {
      return super.previewTextScale(value);
    } finally {
      _$_SettingsStoreActionController.endAction(_$actionInfo);
    }
  }

  @override
  String toString() {
    return '''
darkMode: ${darkMode},
textScale: ${textScale},
translation: ${translation},
autoDownload: ${autoDownload},
lastReadBookId: ${lastReadBookId},
lastReadChapter: ${lastReadChapter},
lastReadVerse: ${lastReadVerse},
zoomPercent: ${zoomPercent}
    ''';
  }
}
