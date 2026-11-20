// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'video_store.dart';

// **************************************************************************
// StoreGenerator
// **************************************************************************

// ignore_for_file: non_constant_identifier_names, unnecessary_brace_in_string_interps, unnecessary_lambdas, prefer_expression_function_bodies, lines_longer_than_80_chars, avoid_as, avoid_annotating_with_dynamic, no_leading_underscores_for_local_identifiers

mixin _$VideoStore on _VideoStore, Store {
  late final _$readyAtom = Atom(name: '_VideoStore.ready', context: context);

  @override
  bool get ready {
    _$readyAtom.reportRead();
    return super.ready;
  }

  @override
  set ready(bool value) {
    _$readyAtom.reportWrite(value, super.ready, () {
      super.ready = value;
    });
  }

  late final _$errorAtom = Atom(name: '_VideoStore.error', context: context);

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

  late final _$controllerAtom = Atom(
    name: '_VideoStore.controller',
    context: context,
  );

  @override
  VideoPlayerController? get controller {
    _$controllerAtom.reportRead();
    return super.controller;
  }

  @override
  set controller(VideoPlayerController? value) {
    _$controllerAtom.reportWrite(value, super.controller, () {
      super.controller = value;
    });
  }

  late final _$speedAtom = Atom(name: '_VideoStore.speed', context: context);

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

  late final _$openAsyncAction = AsyncAction(
    '_VideoStore.open',
    context: context,
  );

  @override
  Future<void> open(String url) {
    return _$openAsyncAction.run(() => super.open(url));
  }

  late final _$togglePlayAsyncAction = AsyncAction(
    '_VideoStore.togglePlay',
    context: context,
  );

  @override
  Future<void> togglePlay() {
    return _$togglePlayAsyncAction.run(() => super.togglePlay());
  }

  late final _$seekToAsyncAction = AsyncAction(
    '_VideoStore.seekTo',
    context: context,
  );

  @override
  Future<void> seekTo(Duration position) {
    return _$seekToAsyncAction.run(() => super.seekTo(position));
  }

  late final _$setSpeedAsyncAction = AsyncAction(
    '_VideoStore.setSpeed',
    context: context,
  );

  @override
  Future<void> setSpeed(double value) {
    return _$setSpeedAsyncAction.run(() => super.setSpeed(value));
  }

  late final _$cycleSpeedAsyncAction = AsyncAction(
    '_VideoStore.cycleSpeed',
    context: context,
  );

  @override
  Future<void> cycleSpeed() {
    return _$cycleSpeedAsyncAction.run(() => super.cycleSpeed());
  }

  late final _$closeAsyncAction = AsyncAction(
    '_VideoStore.close',
    context: context,
  );

  @override
  Future<void> close() {
    return _$closeAsyncAction.run(() => super.close());
  }

  late final _$_VideoStoreActionController = ActionController(
    name: '_VideoStore',
    context: context,
  );

  @override
  void fail(String message) {
    final _$actionInfo = _$_VideoStoreActionController.startAction(
      name: '_VideoStore.fail',
    );
    try {
      return super.fail(message);
    } finally {
      _$_VideoStoreActionController.endAction(_$actionInfo);
    }
  }

  @override
  String toString() {
    return '''
ready: ${ready},
error: ${error},
controller: ${controller},
speed: ${speed}
    ''';
  }
}
