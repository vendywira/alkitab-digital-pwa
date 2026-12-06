// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'download_store.dart';

// **************************************************************************
// StoreGenerator
// **************************************************************************

// ignore_for_file: non_constant_identifier_names, unnecessary_brace_in_string_interps, unnecessary_lambdas, prefer_expression_function_bodies, lines_longer_than_80_chars, avoid_as, avoid_annotating_with_dynamic, no_leading_underscores_for_local_identifiers

mixin _$DownloadStore on _DownloadStore, Store {
  late final _$isLoadingAtom = Atom(
    name: '_DownloadStore.isLoading',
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

  late final _$progressAtom = Atom(
    name: '_DownloadStore.progress',
    context: context,
  );

  @override
  double get progress {
    _$progressAtom.reportRead();
    return super.progress;
  }

  @override
  set progress(double value) {
    _$progressAtom.reportWrite(value, super.progress, () {
      super.progress = value;
    });
  }

  late final _$errorAtom = Atom(name: '_DownloadStore.error', context: context);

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

  late final _$manifestAtom = Atom(
    name: '_DownloadStore.manifest',
    context: context,
  );

  @override
  Manifest? get manifest {
    _$manifestAtom.reportRead();
    return super.manifest;
  }

  @override
  set manifest(Manifest? value) {
    _$manifestAtom.reportWrite(value, super.manifest, () {
      super.manifest = value;
    });
  }

  late final _$doneAtom = Atom(name: '_DownloadStore.done', context: context);

  @override
  bool get done {
    _$doneAtom.reportRead();
    return super.done;
  }

  @override
  set done(bool value) {
    _$doneAtom.reportWrite(value, super.done, () {
      super.done = value;
    });
  }

  late final _$translationsAtom = Atom(
    name: '_DownloadStore.translations',
    context: context,
  );

  @override
  List<Manifest> get translations {
    _$translationsAtom.reportRead();
    return super.translations;
  }

  @override
  set translations(List<Manifest> value) {
    _$translationsAtom.reportWrite(value, super.translations, () {
      super.translations = value;
    });
  }

  late final _$activeTranslationAtom = Atom(
    name: '_DownloadStore.activeTranslation',
    context: context,
  );

  @override
  String get activeTranslation {
    _$activeTranslationAtom.reportRead();
    return super.activeTranslation;
  }

  @override
  set activeTranslation(String value) {
    _$activeTranslationAtom.reportWrite(value, super.activeTranslation, () {
      super.activeTranslation = value;
    });
  }

  late final _$activeVersionAtom = Atom(
    name: '_DownloadStore.activeVersion',
    context: context,
  );

  @override
  int get activeVersion {
    _$activeVersionAtom.reportRead();
    return super.activeVersion;
  }

  @override
  set activeVersion(int value) {
    _$activeVersionAtom.reportWrite(value, super.activeVersion, () {
      super.activeVersion = value;
    });
  }

  late final _$downloadingIdAtom = Atom(
    name: '_DownloadStore.downloadingId',
    context: context,
  );

  @override
  String? get downloadingId {
    _$downloadingIdAtom.reportRead();
    return super.downloadingId;
  }

  @override
  set downloadingId(String? value) {
    _$downloadingIdAtom.reportWrite(value, super.downloadingId, () {
      super.downloadingId = value;
    });
  }

  late final _$loadManifestAsyncAction = AsyncAction(
    '_DownloadStore.loadManifest',
    context: context,
  );

  @override
  Future<void> loadManifest() {
    return _$loadManifestAsyncAction.run(() => super.loadManifest());
  }

  late final _$loadTranslationsAsyncAction = AsyncAction(
    '_DownloadStore.loadTranslations',
    context: context,
  );

  @override
  Future<void> loadTranslations() {
    return _$loadTranslationsAsyncAction.run(() => super.loadTranslations());
  }

  late final _$downloadAsyncAction = AsyncAction(
    '_DownloadStore.download',
    context: context,
  );

  @override
  Future<bool> download() {
    return _$downloadAsyncAction.run(() => super.download());
  }

  late final _$downloadTranslationAsyncAction = AsyncAction(
    '_DownloadStore.downloadTranslation',
    context: context,
  );

  @override
  Future<bool> downloadTranslation(Manifest m) {
    return _$downloadTranslationAsyncAction.run(
      () => super.downloadTranslation(m),
    );
  }

  late final _$_DownloadStoreActionController = ActionController(
    name: '_DownloadStore',
    context: context,
  );

  @override
  void setActiveLocal(String translation, int version) {
    final _$actionInfo = _$_DownloadStoreActionController.startAction(
      name: '_DownloadStore.setActiveLocal',
    );
    try {
      return super.setActiveLocal(translation, version);
    } finally {
      _$_DownloadStoreActionController.endAction(_$actionInfo);
    }
  }

  @override
  String toString() {
    return '''
isLoading: ${isLoading},
progress: ${progress},
error: ${error},
manifest: ${manifest},
done: ${done},
translations: ${translations},
activeTranslation: ${activeTranslation},
activeVersion: ${activeVersion},
downloadingId: ${downloadingId}
    ''';
  }
}
