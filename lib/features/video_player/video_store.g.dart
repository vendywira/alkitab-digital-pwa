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

  late final _$openAsyncAction = AsyncAction(
    '_VideoStore.open',
    context: context,
  );

  @override
  Future<void> open(String blobUrl) {
    return _$openAsyncAction.run(() => super.open(blobUrl));
  }

  late final _$togglePlayAsyncAction = AsyncAction(
    '_VideoStore.togglePlay',
    context: context,
  );

  @override
  Future<void> togglePlay() {
    return _$togglePlayAsyncAction.run(() => super.togglePlay());
  }

  @override
  String toString() {
    return '''
ready: ${ready},
error: ${error}
    ''';
  }
}
