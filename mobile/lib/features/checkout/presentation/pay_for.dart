import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../orders/domain/order.dart';
import '../application/payment_controller.dart';

/// Starts paying for a new order and opens its page.
///
/// The payment window waits until the page stands: a fast answer would otherwise put it underneath.
Future<void> payFor(BuildContext context, WidgetRef ref, Order order, String method, {bool replace = false}) async {
  final router = GoRouter.of(context);
  final stage = Completer<void>();
  final payment = ref.read(paymentProvider.notifier).pay(order.id, method, stage: stage.future);
  final place = '/orders/${order.id}';
  unawaited(replace ? router.pushReplacement(place) : router.push(place));
  for (var i = 0; i < 30 && router.state.uri.path != place; i++) {
    WidgetsBinding.instance.scheduleFrame();
    await WidgetsBinding.instance.endOfFrame;
  }
  WidgetsBinding.instance.scheduleFrame();
  await WidgetsBinding.instance.endOfFrame;
  stage.complete();
  await payment;
}
