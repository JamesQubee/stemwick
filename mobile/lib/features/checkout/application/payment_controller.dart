import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:payflow/payflow.dart';

import '../../../app/services.dart';
import '../../../core/region.dart';
import '../../../shared/attention.dart';
import '../../orders/application/orders_controller.dart';
import '../../orders/domain/order.dart';
import '../data/methods_repository.dart';
import '../data/payment_gateway.dart';
import '../domain/device_window.dart';
import '../domain/method.dart';

/// What a payment looks like on this device. Set in `main()`, replaced in tests.
final deviceWindowProvider = Provider<DeviceWindow>((_) => throw UnimplementedError('set in main()'));

final methodsRepositoryProvider = Provider((ref) => MethodsRepository(ref.watch(apiProvider)));

/// The one payment this device is busy with.
class PaymentController extends Notifier<FlowStep> {
  late PaymentFlow _flow;

  @override
  FlowStep build() {
    _flow = PaymentFlow(
      gateway: HttpPaymentGateway(ref.watch(apiProvider)),
      window: ref.watch(deviceWindowProvider),
      store: PrefsPendingStore(ref.watch(preferencesProvider)),
      wait: ref.watch(attentionProvider).rest,
    );
    final flow = _flow;
    final steps = flow.steps.listen(_onStep);
    // Back from a bank app or from behind another window: look at once instead of waiting.
    final lifecycle = AppLifecycleListener(onResume: () => unawaited(flow.recheck()));
    ref.onDispose(() {
      lifecycle.dispose();
      unawaited(steps.cancel());
      unawaited(flow.close());
    });
    return flow.step;
  }

  void _onStep(FlowStep step) {
    state = step;
    final orderId = switch (step) {
      Finished(:final payment) => payment.orderId,
      Broken(:final orderId) => orderId,
      _ => null,
    };
    if (orderId != null) ref.invalidate(orderProvider(orderId));
  }

  Future<void> pay(String orderId, String method, {Future<void>? stage}) =>
      _flow.pay(orderId: orderId, method: method, stage: stage);
  Future<void> recheck() => _flow.recheck();
  Future<void> retry() => _flow.retry();

  bool _follows(Payment p) => switch (_flow.step) {
    Waiting(:final payment) => payment.id == p.id,
    _ => false,
  };

  /// Opens the window again, also for a payment this device did not start (from the order list, or
  /// after a reload).
  Future<void> goOn(Payment open) => _follows(open) ? _flow.reopen() : _flow.takeOver(open);

  /// "Another way to pay": closes the attempt first, so that two can never be open side by side.
  Future<void> giveUp(Payment open) async {
    if (!_follows(open)) await _flow.takeOver(open, openWindow: false);
    await _flow.abandon();
  }

  /// Leaves a finished attempt behind so that a new way to pay can be chosen.
  void clear() => _flow.reset();

  /// After a cold start: the order whose payment was interrupted, if any.
  Future<String?> resume() => _flow.resume();
}

final paymentProvider = NotifierProvider<PaymentController, FlowStep>(PaymentController.new);

typedef MethodsFor = ({Region region, OrderKind kind});

/// Ways to pay here and now: what the server offers, minus what this device cannot show.
final methodsProvider = FutureProvider.autoDispose.family<List<MethodOffer>, MethodsFor>((ref, where) async {
  final kind = switch (where.kind) {
    OrderKind.shop => 'shop',
    OrderKind.plan => 'plan',
    OrderKind.classSeat => 'class',
  };
  final offers = await ref.watch(methodsRepositoryProvider).offers(where.region, kind);
  final window = ref.watch(deviceWindowProvider);
  final usable = <MethodOffer>[];
  for (final o in offers) {
    final wallet = o.code == 'apple_pay' || o.code == 'google_pay';
    if (!wallet || await window.supports(o.code)) usable.add(o);
  }
  return usable;
});
