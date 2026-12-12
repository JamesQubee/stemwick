import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../orders/domain/order.dart';
import '../application/payment_controller.dart';

/// Opens the page of a new order and starts paying for it.
///
/// The page comes first, and the payment waits until it stands: a fast answer would otherwise put the
/// payment window underneath it.
Future<void> payFor(BuildContext context, WidgetRef ref, Order order, String method, {bool replace = false}) async {
  final router = GoRouter.of(context);
  final payment = ref.read(paymentProvider.notifier);
  final place = '/orders/${order.id}';
  unawaited(replace ? router.pushReplacement(place) : router.push(place));
  for (var i = 0; i < 30 && router.state.uri.path != place; i++) {
    WidgetsBinding.instance.scheduleFrame();
    await WidgetsBinding.instance.endOfFrame;
  }
  WidgetsBinding.instance.scheduleFrame();
  await WidgetsBinding.instance.endOfFrame;
  await payment.pay(order.id, method);
}
