import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:payflow/payflow.dart';

import '../../../app/services.dart';
import '../../../core/region.dart';
import '../../orders/application/orders_controller.dart';
import '../../orders/domain/order.dart';
import '../data/payment_gateway.dart';
import '../data/stripe/stripe_window.dart';
import '../data/stripe/stripe_window_native.dart' if (dart.library.js_interop) '../data/stripe/stripe_window_web.dart';
import '../domain/method.dart';
import '../presentation/simulated_card_sheet.dart';

final stripeWindowProvider = Provider<StripeWindow?>((ref) {
  final key = ref.watch(configProvider).value?.stripeKey;
  return key == null ? null : makeStripeWindow(publishableKey: key, navigator: ref.watch(navigatorKeyProvider));
});

/// Picks the window that fits what the server asked for.
class _Window implements PaymentWindow {
  const _Window(this._ref);
  final Ref _ref;

  @override
  Future<WindowResult?> open(Payment payment) async => switch (payment.action) {
    final StripeAction action => await _openStripe(payment, action),
    SimulatedCardAction() => await showSimulatedCard(_ref.read(navigatorKeyProvider), payment),
    // The code is part of the order screen.
    QrAction() => null,
    null => WindowResult.dismissed,
  };

  Future<WindowResult> _openStripe(Payment payment, StripeAction action) async {
    await _ref.read(configProvider.future);
    final window = _ref.read(stripeWindowProvider);
    if (window == null) throw const Refused('stripe_not_configured');
    return window.open(payment, action);
  }
}

/// The one payment this device is busy with.
class PaymentController extends Notifier<FlowStep> {
  late PaymentFlow _flow;

  @override
  FlowStep build() {
    _flow = PaymentFlow(
      gateway: HttpPaymentGateway(ref.watch(apiProvider)),
      window: _Window(ref),
      store: PrefsPendingStore(ref.watch(preferencesProvider)),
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

  Future<void> pay(String orderId, String method) => _flow.pay(orderId: orderId, method: method);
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
  final answer = await ref.watch(apiProvider).open('/methods?region=${where.region.code}&kind=$kind') as List<Object?>;
  final offers = [for (final o in answer) MethodOffer.fromJson(o! as Map<String, Object?>)];
  await ref.watch(configProvider.future);
  final window = ref.watch(stripeWindowProvider);
  final usable = <MethodOffer>[];
  for (final o in offers) {
    final wallet = o.code == 'apple_pay' || o.code == 'google_pay';
    if (!wallet || (window != null && await window.supports(o.code))) usable.add(o);
  }
  return usable;
});
