import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:payflow/payflow.dart' show UnknownOutcome;

import '../../../app/services.dart';
import '../data/orders_repository.dart';
import '../domain/event.dart';
import '../domain/order.dart';

final ordersRepositoryProvider = Provider((ref) => OrdersRepository(ref.watch(apiProvider)));

final ordersProvider = FutureProvider.autoDispose<List<Order>>((ref) => ref.watch(ordersRepositoryProvider).all());

/// True while the lab is playing with an order, so that the screen follows every step.
class FastRefresh extends Notifier<bool> {
  @override
  bool build() => false;
  void set(bool on) => state = on;
}

final fastRefreshProvider = NotifierProvider<FastRefresh, bool>(FastRefresh.new);

/// An order that keeps itself up to date while someone is looking at it: quickly while a payment is
/// open, slowly afterwards.
final orderProvider = StreamProvider.autoDispose.family<Order, String>((ref, id) async* {
  final repository = ref.watch(ordersRepositoryProvider);
  final fast = ref.watch(fastRefreshProvider);
  var alive = true;
  ref.onDispose(() => alive = false);
  var loaded = false;
  while (alive) {
    Order? order;
    try {
      order = await repository.byId(id);
      loaded = true;
      yield order;
    } on UnknownOutcome {
      // Without a first answer the screen has nothing to show; later a dead spot is no reason to blank it.
      if (!loaded) rethrow;
    }
    final open = order == null || (order.status == OrderStatus.open && order.payments.isNotEmpty);
    await Future<void>.delayed(Duration(milliseconds: fast ? 900 : (open ? 1800 : 8000)));
  }
});

final orderEventsProvider = FutureProvider.autoDispose.family<List<PaymentEvent>, String>((ref, id) {
  // Read again whenever the order has changed.
  ref.watch(orderProvider(id));
  return ref.watch(ordersRepositoryProvider).events(orderId: id);
});
