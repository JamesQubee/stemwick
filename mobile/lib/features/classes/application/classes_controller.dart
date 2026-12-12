import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:payflow/payflow.dart' show UnknownOutcome;

import '../../../app/services.dart';
import '../../../core/money.dart';
import '../../bouquet/application/bouquet_controller.dart';
import '../../orders/application/orders_controller.dart';
import '../../orders/domain/order.dart';
import '../data/classes_repository.dart';
import '../domain/flower_class.dart';

final classesRepositoryProvider = Provider((ref) => ClassesRepository(ref.watch(apiProvider)));

final classInfosProvider = FutureProvider((ref) => ref.watch(classesRepositoryProvider).infos());

/// The timetable with all seats, read again every few seconds: other people take seats too.
final sessionsProvider = StreamProvider.autoDispose<List<ClassSession>>((ref) async* {
  final repository = ref.watch(classesRepositoryProvider);
  var alive = true;
  ref.onDispose(() => alive = false);
  var loaded = false;
  while (alive) {
    try {
      final sessions = await repository.sessions();
      loaded = true;
      yield sessions;
    } on UnknownOutcome {
      if (!loaded) rethrow;
    }
    await Future<void>.delayed(const Duration(seconds: 4));
  }
});

/// Null until the timetable is here, or if the class has begun.
final sessionProvider = Provider.autoDispose.family<ClassSession?, String>(
  (ref, id) => ref.watch(sessionsProvider).value?.where((s) => s.id == id).firstOrNull,
);

class SeatController {
  const SeatController(this._ref);
  final Ref _ref;

  Future<void> hold(ClassSession session, int seat) async {
    try {
      await _ref.read(classesRepositoryProvider).hold(session.id, seat);
    } finally {
      // Also when refused: the table has to show who sits there now.
      await _reload();
    }
  }

  Future<void> release(ClassSession session) async {
    await _ref.read(classesRepositoryProvider).release(session.id);
    await _reload();
  }

  Future<Order> order(ClassSession session, int seat, Money deposit) async {
    final order = await _ref
        .read(ordersRepositoryProvider)
        .createSeat(region: _ref.read(regionProvider), expected: deposit, sessionId: session.id, seat: seat);
    _ref.invalidate(ordersProvider);
    return order;
  }

  Future<void> _reload() async {
    _ref.invalidate(sessionsProvider);
    await _ref.read(sessionsProvider.future);
  }
}

final seatControllerProvider = Provider(SeatController.new);
