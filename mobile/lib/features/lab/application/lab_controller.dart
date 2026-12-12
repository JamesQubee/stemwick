import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:payflow/payflow.dart' show UnknownOutcome;

import '../../../app/services.dart';
import '../../../shared/attention.dart';
import '../../orders/application/orders_controller.dart';
import '../../orders/domain/event.dart';
import '../../plans/application/plans_controller.dart';
import '../data/lab_repository.dart';
import '../domain/lab.dart';

final labRepositoryProvider = Provider((ref) => LabRepository(ref.watch(apiProvider)));

class LabState {
  const LabState({this.runs = const {}, this.playing, this.queue = 0, this.armed, this.trouble = false});

  /// The latest play of each scenario.
  final Map<Scenario, Run> runs;

  /// What is being played now.
  final Scenario? playing;

  /// Position within "Play all", from 1; 0 when a single scenario is played.
  final int queue;
  final Fault? armed;

  /// The server could not be reached during a play.
  final bool trouble;

  Run? get current => playing == null ? null : runs[playing];

  LabState copyWith({
    Map<Scenario, Run>? runs,
    Scenario? Function()? playing,
    int? queue,
    Fault? Function()? armed,
    bool? trouble,
  }) => LabState(
    runs: runs ?? this.runs,
    playing: playing == null ? this.playing : playing(),
    queue: queue ?? this.queue,
    armed: armed == null ? this.armed : armed(),
    trouble: trouble ?? this.trouble,
  );
}

/// Plays accidents step by step, so that the phone beside the panel can be watched living through them.
class LabController extends Notifier<LabState> {
  bool _alive = true;

  @override
  LabState build() {
    _alive = true;
    ref.onDispose(() => _alive = false);
    unawaited(_loadLast());
    return const LabState();
  }

  Future<void> _loadLast() async {
    try {
      final runs = await ref.read(labRepositoryProvider).lastRuns();
      if (_alive) state = state.copyWith(runs: {for (final r in runs) r.scenario: r, ...state.runs});
    } on Exception {
      // The panel works without old results.
    }
  }

  Future<void> play(Scenario scenario) async {
    if (state.playing != null) return;
    await _play(scenario);
    _stop();
  }

  Future<void> playAll() async {
    if (state.playing != null) return;
    for (final (i, s) in Scenario.values.indexed) {
      if (!_alive) return;
      state = state.copyWith(queue: i + 1);
      await _play(s);
      if (state.trouble) break;
      await Future<void>.delayed(const Duration(milliseconds: 900));
    }
    _stop();
  }

  void _stop() {
    if (!_alive) return;
    state = state.copyWith(playing: () => null, queue: 0);
    ref.read(fastRefreshProvider.notifier).set(false);
    ref.invalidate(ordersProvider);
  }

  Future<void> _play(Scenario scenario) async {
    state = state.copyWith(playing: () => scenario, armed: () => null, trouble: false);
    ref.read(fastRefreshProvider.notifier).set(true);
    final repository = ref.read(labRepositoryProvider);
    try {
      var run = await repository.start(scenario);
      _keep(run);
      while (_alive && !run.over) {
        final before = run.step;
        run = await repository.step(run);
        _keep(run);
        // Show each step before the next one: the point is to watch.
        await Future<void>.delayed(Duration(milliseconds: run.step == before ? 350 : 800));
      }
    } on Exception {
      if (_alive) state = state.copyWith(trouble: true);
    }
    if (_alive) ref.invalidate(booksProvider);
  }

  void _keep(Run run) {
    if (!_alive) return;
    state = state.copyWith(runs: {...state.runs, run.scenario: run});
    if (run.orderId != null) ref.invalidate(orderProvider(run.orderId!));
    if (run.planId != null) ref.invalidate(currentPlanProvider);
  }

  Future<void> arm(Fault fault) async {
    await ref.read(labRepositoryProvider).arm(fault);
    if (_alive) state = state.copyWith(armed: () => fault);
  }

  void _seen(Iterable<PaymentEvent> events) {
    final armed = state.armed;
    if (armed != null && events.any((e) => e.type == armed.seenAs)) state = state.copyWith(armed: () => null);
  }
}

final labProvider = NotifierProvider<LabController, LabState>(LabController.new);

/// Counts the money again whenever a payment has moved.
final booksProvider = FutureProvider.autoDispose<List<Books>>((ref) => ref.watch(labRepositoryProvider).books());

/// Everything the server has seen for this visitor, newest last.
final feedProvider = StreamProvider.autoDispose<List<PaymentEvent>>((ref) async* {
  final repository = ref.watch(ordersRepositoryProvider);
  final attention = ref.watch(attentionProvider);
  var alive = true;
  ref.onDispose(() => alive = false);
  var events = const <PaymentEvent>[];
  var first = true;
  while (alive) {
    try {
      final fresh = await repository.events(after: events.isEmpty ? 0 : events.last.id);
      if (!alive) return;
      if (fresh.isNotEmpty || first) {
        events = [...events, ...fresh];
        if (events.length > 80) events = events.sublist(events.length - 80);
        yield events;
      }
      if (fresh.isNotEmpty && !first) {
        ref.read(labProvider.notifier)._seen(fresh);
        if (fresh.any((e) => e.moved || e.source == EventSource.provider)) ref.invalidate(booksProvider);
      }
      first = false;
    } on UnknownOutcome {
      // No connection: the lines stay, the next round catches up.
    }
    if (alive) await attention.rest(Duration(milliseconds: ref.read(fastRefreshProvider) ? 800 : 1800));
  }
});
