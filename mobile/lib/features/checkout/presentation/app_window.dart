import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:payflow/payflow.dart';

import '../../../app/services.dart';
import '../domain/device_window.dart';
import 'simulated_card_sheet.dart';
import 'stripe/stripe_window.dart';
import 'stripe/stripe_window_native.dart' if (dart.library.js_interop) 'stripe/stripe_window_web.dart';

/// Picks the window that fits what the server asked for.
class AppWindow implements DeviceWindow {
  AppWindow(this._ref);
  final Ref _ref;
  StripeWindow? _stripe;

  /// Null when the server has no Stripe key and simulates cards.
  Future<StripeWindow?> _stripeWindow() async {
    final key = (await _ref.read(configProvider.future)).stripeKey;
    if (key == null) return null;
    return _stripe ??= makeStripeWindow(publishableKey: key, navigator: _ref.read(navigatorKeyProvider));
  }

  @override
  Future<bool> supports(String method) async => await (await _stripeWindow())?.supports(method) ?? false;

  @override
  Future<WindowResult?> open(Payment payment) async => switch (payment.action) {
    final StripeAction action => await _openStripe(payment, action),
    SimulatedCardAction() => await showSimulatedCard(_ref.read(navigatorKeyProvider), payment),
    // The code is part of the order screen.
    QrAction() => null,
    null => WindowResult.dismissed,
  };

  Future<WindowResult> _openStripe(Payment payment, StripeAction action) async {
    final window = await _stripeWindow();
    if (window == null) throw const Refused('stripe_not_configured');
    return window.open(payment, action);
  }
}
