import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:payflow/payflow.dart' show UnknownOutcome;

import '../../../app/services.dart';
import '../../../core/money.dart';
import '../../bouquet/application/bouquet_controller.dart';
import '../../orders/application/orders_controller.dart';
import '../../orders/domain/order.dart';
import '../data/plans_repository.dart';
import '../domain/plan.dart';

final plansRepositoryProvider = Provider((ref) => PlansRepository(ref.watch(apiProvider)));

/// The running plan, kept up to date while someone looks at it: quickly while its clock is moving.
final currentPlanProvider = StreamProvider.autoDispose<Plan?>((ref) async* {
  final repository = ref.watch(plansRepositoryProvider);
  final fast = ref.watch(fastRefreshProvider);
  var alive = true;
  ref.onDispose(() => alive = false);
  var loaded = false;
  while (alive) {
    Plan? plan;
    try {
      plan = await repository.current();
      loaded = true;
      yield plan;
    } on UnknownOutcome {
      if (!loaded) rethrow;
    }
    await Future<void>.delayed(Duration(milliseconds: fast || (plan?.busy ?? false) ? 900 : 8000));
  }
});

class PlanDraft {
  const PlanDraft({this.size = PlanSize.m, this.everyWeeks = 1});
  final PlanSize size;
  final int everyWeeks;
}

class PlanController extends Notifier<PlanDraft> {
  @override
  PlanDraft build() => const PlanDraft();

  void chooseSize(PlanSize size) => state = PlanDraft(size: size, everyWeeks: state.everyWeeks);
  void chooseWeeks(int weeks) => state = PlanDraft(size: state.size, everyWeeks: weeks);

  Future<Order> subscribe(Money expected) async {
    final order = await ref
        .read(ordersRepositoryProvider)
        .createPlan(
          region: ref.read(regionProvider),
          expected: expected,
          size: state.size,
          everyWeeks: state.everyWeeks,
        );
    ref.invalidate(ordersProvider);
    return order;
  }

  Future<void> change(Plan plan, PlanAction action) => _then(_repository.change(plan.id, action));
  Future<void> jump(Plan plan) => _then(_repository.jump(plan.id));
  Future<void> breakCard(Plan plan) => _then(_repository.useCard(plan.id, good: false));

  /// Another card, and the overdue bill is paid with it at once.
  Future<void> payOverdue(Plan plan) => _then(() async {
    await _repository.useCard(plan.id, good: true);
    await _repository.payOverdue(plan.id);
  }());

  PlansRepository get _repository => ref.read(plansRepositoryProvider);

  Future<void> _then(Future<void> work) async {
    await work;
    ref.invalidate(currentPlanProvider);
    // Wait for the new state, so that a button stays busy until the screen has changed.
    await ref.read(currentPlanProvider.future);
  }
}

final planProvider = NotifierProvider<PlanController, PlanDraft>(PlanController.new);

/// What each size costs here, or null where plans are not sold.
final planPriceProvider = Provider.autoDispose.family<Money?, PlanSize>(
  (ref, size) => ref.watch(priceListProvider).value?.priceOf(size.itemId, ref.watch(regionProvider)),
);
