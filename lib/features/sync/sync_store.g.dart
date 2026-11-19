// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sync_store.dart';

// **************************************************************************
// StoreGenerator
// **************************************************************************

// ignore_for_file: non_constant_identifier_names, unnecessary_brace_in_string_interps, unnecessary_lambdas, prefer_expression_function_bodies, lines_longer_than_80_chars, avoid_as, avoid_annotating_with_dynamic, no_leading_underscores_for_local_identifiers

mixin _$SyncStore on _SyncStore, Store {
  late final _$isSyncingAtom = Atom(
    name: '_SyncStore.isSyncing',
    context: context,
  );

  @override
  bool get isSyncing {
    _$isSyncingAtom.reportRead();
    return super.isSyncing;
  }

  @override
  set isSyncing(bool value) {
    _$isSyncingAtom.reportWrite(value, super.isSyncing, () {
      super.isSyncing = value;
    });
  }

  late final _$progressAtom = Atom(
    name: '_SyncStore.progress',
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

  late final _$messageAtom = Atom(name: '_SyncStore.message', context: context);

  @override
  String? get message {
    _$messageAtom.reportRead();
    return super.message;
  }

  @override
  set message(String? value) {
    _$messageAtom.reportWrite(value, super.message, () {
      super.message = value;
    });
  }

  late final _$outcomeAtom = Atom(name: '_SyncStore.outcome', context: context);

  @override
  SyncOutcome? get outcome {
    _$outcomeAtom.reportRead();
    return super.outcome;
  }

  @override
  set outcome(SyncOutcome? value) {
    _$outcomeAtom.reportWrite(value, super.outcome, () {
      super.outcome = value;
    });
  }

  late final _$checkAsyncAction = AsyncAction(
    '_SyncStore.check',
    context: context,
  );

  @override
  Future<void> check() {
    return _$checkAsyncAction.run(() => super.check());
  }

  @override
  String toString() {
    return '''
isSyncing: ${isSyncing},
progress: ${progress},
message: ${message},
outcome: ${outcome}
    ''';
  }
}
