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
  Future<void> playChapter({required int bookId, required int chapter}) {
    final _$actionInfo = _$_AudioStoreActionController.startAction(
      name: '_AudioStore.playChapter',
    );
    try {
      return super.playChapter(bookId: bookId, chapter: chapter);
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
currentKey: ${currentKey}
    ''';
  }
}
