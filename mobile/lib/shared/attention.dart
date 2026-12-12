import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:payflow/payflow.dart' show UnknownOutcome;

/// Whether anybody is looking. A screen that nobody sees should cost neither battery nor server time.
class Attention {
  Attention() {
    _lifecycle = AppLifecycleListener(onStateChange: _changed);
  }

  static const _patience = Duration(minutes: 3);

  late final AppLifecycleListener _lifecycle;
  DateTime _lastTouch = DateTime.now();
  bool _shown = true;
  Completer<void> _wake = Completer();

  bool get _away => DateTime.now().difference(_lastTouch) > _patience;

  void _changed(AppLifecycleState state) {
    // "Inactive" is still on screen: another window has the focus, or a system dialog is open.
    _shown = state == AppLifecycleState.resumed || state == AppLifecycleState.inactive;
    if (_shown) _awake();
  }

  /// Called for every touch or move of the pointer.
  void touch() {
    final wasAway = _away;
    _lastTouch = DateTime.now();
    if (wasAway) _awake();
  }

  void _awake() {
    _lastTouch = DateTime.now();
    _wake.complete();
    _wake = Completer();
  }

  /// The pause between two questions to the server: [usual] while somebody is there, much longer when
  /// nobody has touched the screen for minutes, and until it is shown again when it is hidden.
  Future<void> rest(Duration usual) async {
    if (!_shown) return _wake.future;
    if (!_away) return Future.delayed(usual);
    await Future.any([Future<void>.delayed(usual * 12), _wake.future]);
  }

  void dispose() => _lifecycle.dispose();
}

final attentionProvider = Provider<Attention>((ref) {
  final attention = Attention();
  ref.onDispose(attention.dispose);
  return attention;
});

/// Reads something again and again for as long as it is watched. Without a first answer the screen has
/// nothing to show, so that error gets through; later a dead spot is no reason to blank it.
Stream<T> poll<T>(Ref ref, Future<T> Function() read, {required Duration Function(T? last) every}) async* {
  final attention = ref.watch(attentionProvider);
  var alive = true;
  ref.onDispose(() => alive = false);
  var loaded = false;
  while (alive) {
    T? last;
    try {
      yield last = await read();
      loaded = true;
    } on UnknownOutcome {
      if (!loaded) rethrow;
    }
    if (alive) await attention.rest(every(last));
  }
}
