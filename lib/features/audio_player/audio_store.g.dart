// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'audio_store.dart';

// **************************************************************************
// StoreGenerator
// **************************************************************************

// ignore_for_file: non_constant_identifier_names, unnecessary_brace_in_string_interps, unnecessary_lambdas, prefer_expression_function_bodies, lines_longer_than_80_chars, avoid_as, avoid_annotating_with_dynamic, no_leading_underscores_for_local_identifiers

mixin _$AudioStore on _AudioStore, Store {
  late final _$playingAtom = Atom(
    name: '_AudioStore.playing',
    context: context,
  );

  @override
  bool get playing {
    _$playingAtom.reportRead();
    return super.playing;
  }

  @override
  set playing(bool value) {
    _$playingAtom.reportWrite(value, super.playing, () {
      super.playing = value;
    });
  }

  late final _$completedAtom = Atom(
    name: '_AudioStore.completed',
    context: context,
  );

  @override
  bool get completed {
    _$completedAtom.reportRead();
    return super.completed;
  }

  @override
  set completed(bool value) {
    _$completedAtom.reportWrite(value, super.completed, () {
      super.completed = value;
    });
  }

  late final _$positionAtom = Atom(
    name: '_AudioStore.position',
    context: context,
  );

  @override
  Duration get position {
    _$positionAtom.reportRead();
    return super.position;
  }

  @override
  set position(Duration value) {
    _$positionAtom.reportWrite(value, super.position, () {
      super.position = value;
    });
  }

  late final _$durationAtom = Atom(
    name: '_AudioStore.duration',
    context: context,
  );

  @override
  Duration get duration {
    _$durationAtom.reportRead();
    return super.duration;
  }

  @override
  set duration(Duration value) {
    _$durationAtom.reportWrite(value, super.duration, () {
      super.duration = value;
    });
  }

  late final _$speedAtom = Atom(name: '_AudioStore.speed', context: context);

  @override
  double get speed {
    _$speedAtom.reportRead();
    return super.speed;
  }

  @override
  set speed(double value) {
    _$speedAtom.reportWrite(value, super.speed, () {
      super.speed = value;
    });
  }

  late final _$errorAtom = Atom(name: '_AudioStore.error', context: context);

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

  late final _$currentKeyAtom = Atom(
    name: '_AudioStore.currentKey',
    context: context,
  );

  @override
  String? get currentKey {
    _$currentKeyAtom.reportRead();
    return super.currentKey;
  }

  @override
  set currentKey(String? value) {
    _$currentKeyAtom.reportWrite(value, super.currentKey, () {
      super.currentKey = value;
    });
  }

  late final _$activeVerseAtom = Atom(
    name: '_AudioStore.activeVerse',
    context: context,
  );

  @override
  int get activeVerse {
    _$activeVerseAtom.reportRead();
    return super.activeVerse;
  }

  @override
  set activeVerse(int value) {
    _$activeVerseAtom.reportWrite(value, super.activeVerse, () {
      super.activeVerse = value;
    });
  }

  late final _$followAudioAtom = Atom(
    name: '_AudioStore.followAudio',
    context: context,
  );

  @override
  bool get followAudio {
    _$followAudioAtom.reportRead();
    return super.followAudio;
  }

  @override
  set followAudio(bool value) {
    _$followAudioAtom.reportWrite(value, super.followAudio, () {
      super.followAudio = value;
    });
  }

  late final _$hasAudioAtom = Atom(
    name: '_AudioStore.hasAudio',
    context: context,
  );

  @override
  bool get hasAudio {
    _$hasAudioAtom.reportRead();
    return super.hasAudio;
  }

  @override
  set hasAudio(bool value) {
    _$hasAudioAtom.reportWrite(value, super.hasAudio, () {
      super.hasAudio = value;
    });
  }

  late final _$hasTimingsAtom = Atom(
    name: '_AudioStore.hasTimings',
    context: context,
  );

  @override
  bool get hasTimings {
    _$hasTimingsAtom.reportRead();
    return super.hasTimings;
  }

  @override
  set hasTimings(bool value) {
    _$hasTimingsAtom.reportWrite(value, super.hasTimings, () {
      super.hasTimings = value;
    });
  }

  late final _$audioPlAtom = Atom(
    name: '_AudioStore.audioPl',
    context: context,
  );

  @override
  bool get audioPl {
    _$audioPlAtom.reportRead();
    return super.audioPl;
  }

  @override
  set audioPl(bool value) {
    _$audioPlAtom.reportWrite(value, super.audioPl, () {
      super.audioPl = value;
    });
  }

  late final _$audioPbAtom = Atom(
    name: '_AudioStore.audioPb',
    context: context,
  );

  @override
  bool get audioPb {
    _$audioPbAtom.reportRead();
    return super.audioPb;
  }

  @override
  set audioPb(bool value) {
    _$audioPbAtom.reportWrite(value, super.audioPb, () {
      super.audioPb = value;
    });
  }

  late final _$audioBooksAtom = Atom(
    name: '_AudioStore.audioBooks',
    context: context,
  );

  @override
  Set<int> get audioBooks {
    _$audioBooksAtom.reportRead();
    return super.audioBooks;
  }

  @override
  set audioBooks(Set<int> value) {
    _$audioBooksAtom.reportWrite(value, super.audioBooks, () {
      super.audioBooks = value;
    });
  }

  late final _$downloadingAtom = Atom(
    name: '_AudioStore.downloading',
    context: context,
  );

  @override
  bool get downloading {
    _$downloadingAtom.reportRead();
    return super.downloading;
  }

  @override
  set downloading(bool value) {
    _$downloadingAtom.reportWrite(value, super.downloading, () {
      super.downloading = value;
    });
  }

  late final _$downloadProgressAtom = Atom(
    name: '_AudioStore.downloadProgress',
    context: context,
  );

  @override
  double get downloadProgress {
    _$downloadProgressAtom.reportRead();
    return super.downloadProgress;
  }

  @override
  set downloadProgress(double value) {
    _$downloadProgressAtom.reportWrite(value, super.downloadProgress, () {
      super.downloadProgress = value;
    });
  }

  late final _$activeBookIdAtom = Atom(
    name: '_AudioStore.activeBookId',
    context: context,
  );

  @override
  int get activeBookId {
    _$activeBookIdAtom.reportRead();
    return super.activeBookId;
  }

  @override
  set activeBookId(int value) {
    _$activeBookIdAtom.reportWrite(value, super.activeBookId, () {
      super.activeBookId = value;
    });
  }

  late final _$activeChapterAtom = Atom(
    name: '_AudioStore.activeChapter',
    context: context,
  );

  @override
  int get activeChapter {
    _$activeChapterAtom.reportRead();
    return super.activeChapter;
  }

  @override
  set activeChapter(int value) {
    _$activeChapterAtom.reportWrite(value, super.activeChapter, () {
      super.activeChapter = value;
    });
  }

  late final _$recenterTokenAtom = Atom(
    name: '_AudioStore.recenterToken',
    context: context,
  );

  @override
  int get recenterToken {
    _$recenterTokenAtom.reportRead();
    return super.recenterToken;
  }

  @override
  set recenterToken(int value) {
    _$recenterTokenAtom.reportWrite(value, super.recenterToken, () {
      super.recenterToken = value;
    });
  }

  late final _$loadKeyAsyncAction = AsyncAction(
    '_AudioStore.loadKey',
    context: context,
  );

  @override
  Future<void> loadKey(
    String key, {
    String mime = 'audio/mpeg',
    Duration? duration,
  }) {
    return _$loadKeyAsyncAction.run(
      () => super.loadKey(key, mime: mime, duration: duration),
    );
  }

  late final _$playKeyAsyncAction = AsyncAction(
    '_AudioStore.playKey',
    context: context,
  );

  @override
  Future<void> playKey(
    String key, {
    String mime = 'audio/mpeg',
    Duration? duration,
  }) {
    return _$playKeyAsyncAction.run(
      () => super.playKey(key, mime: mime, duration: duration),
    );
  }

  late final _$toggleKeyAsyncAction = AsyncAction(
    '_AudioStore.toggleKey',
    context: context,
  );

  @override
  Future<void> toggleKey(
    String key, {
    required String mime,
    Duration? duration,
  }) {
    return _$toggleKeyAsyncAction.run(
      () => super.toggleKey(key, mime: mime, duration: duration),
    );
  }

  late final _$seekToAsyncAction = AsyncAction(
    '_AudioStore.seekTo',
    context: context,
  );

  @override
  Future<void> seekTo(Duration target) {
    return _$seekToAsyncAction.run(() => super.seekTo(target));
  }

  late final _$refreshAvailabilityAsyncAction = AsyncAction(
    '_AudioStore.refreshAvailability',
    context: context,
  );

  @override
  Future<void> refreshAvailability(String translationId) {
    return _$refreshAvailabilityAsyncAction.run(
      () => super.refreshAvailability(translationId),
    );
  }

  late final _$playChapterAsyncAction = AsyncAction(
    '_AudioStore.playChapter',
    context: context,
  );

  @override
  Future<void> playChapter({
    required String translationId,
    required int bookId,
    required int chapter,
  }) {
    return _$playChapterAsyncAction.run(
      () => super.playChapter(
        translationId: translationId,
        bookId: bookId,
        chapter: chapter,
      ),
    );
  }

  late final _$playVerseAsyncAction = AsyncAction(
    '_AudioStore.playVerse',
    context: context,
  );

  @override
  Future<void> playVerse({
    required String translationId,
    required int bookId,
    required int chapter,
    required int verse,
    int? endVerse,
  }) {
    return _$playVerseAsyncAction.run(
      () => super.playVerse(
        translationId: translationId,
        bookId: bookId,
        chapter: chapter,
        verse: verse,
        endVerse: endVerse,
      ),
    );
  }

  late final _$cycleSpeedAsyncAction = AsyncAction(
    '_AudioStore.cycleSpeed',
    context: context,
  );

  @override
  Future<void> cycleSpeed() {
    return _$cycleSpeedAsyncAction.run(() => super.cycleSpeed());
  }

  late final _$_AudioStoreActionController = ActionController(
    name: '_AudioStore',
    context: context,
  );

  @override
  void syncPlayerState({
    required ProcessingState processingState,
    required bool playing,
    required Duration position,
    required Duration duration,
  }) {
    final _$actionInfo = _$_AudioStoreActionController.startAction(
      name: '_AudioStore.syncPlayerState',
    );
    try {
      return super.syncPlayerState(
        processingState: processingState,
        playing: playing,
        position: position,
        duration: duration,
      );
    } finally {
      _$_AudioStoreActionController.endAction(_$actionInfo);
    }
  }

  @override
  void setFollowAudio(bool value) {
    final _$actionInfo = _$_AudioStoreActionController.startAction(
      name: '_AudioStore.setFollowAudio',
    );
    try {
      return super.setFollowAudio(value);
    } finally {
      _$_AudioStoreActionController.endAction(_$actionInfo);
    }
  }

  @override
  void resumeFollowing() {
    final _$actionInfo = _$_AudioStoreActionController.startAction(
      name: '_AudioStore.resumeFollowing',
    );
    try {
      return super.resumeFollowing();
    } finally {
      _$_AudioStoreActionController.endAction(_$actionInfo);
    }
  }

  @override
  void recenter() {
    final _$actionInfo = _$_AudioStoreActionController.startAction(
      name: '_AudioStore.recenter',
    );
    try {
      return super.recenter();
    } finally {
      _$_AudioStoreActionController.endAction(_$actionInfo);
    }
  }

  @override
  Future<bool> prepareChapter({
    required String translationId,
    required int bookId,
    required int chapter,
  }) {
    final _$actionInfo = _$_AudioStoreActionController.startAction(
      name: '_AudioStore.prepareChapter',
    );
    try {
      return super.prepareChapter(
        translationId: translationId,
        bookId: bookId,
        chapter: chapter,
      );
    } finally {
      _$_AudioStoreActionController.endAction(_$actionInfo);
    }
  }

  @override
  Future<void> toggle() {
    final _$actionInfo = _$_AudioStoreActionController.startAction(
      name: '_AudioStore.toggle',
    );
    try {
      return super.toggle();
    } finally {
      _$_AudioStoreActionController.endAction(_$actionInfo);
    }
  }

  @override
  Future<void> seekBy(int seconds) {
    final _$actionInfo = _$_AudioStoreActionController.startAction(
      name: '_AudioStore.seekBy',
    );
    try {
      return super.seekBy(seconds);
    } finally {
      _$_AudioStoreActionController.endAction(_$actionInfo);
    }
  }

  @override
  String toString() {
    return '''
playing: ${playing},
completed: ${completed},
position: ${position},
duration: ${duration},
speed: ${speed},
error: ${error},
currentKey: ${currentKey},
activeVerse: ${activeVerse},
followAudio: ${followAudio},
hasAudio: ${hasAudio},
hasTimings: ${hasTimings},
audioPl: ${audioPl},
audioPb: ${audioPb},
audioBooks: ${audioBooks},
downloading: ${downloading},
downloadProgress: ${downloadProgress},
activeBookId: ${activeBookId},
activeChapter: ${activeChapter},
recenterToken: ${recenterToken}
    ''';
  }
}
