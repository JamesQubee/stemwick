import 'package:payflow/payflow.dart';

/// Stripe's side of a payment on this platform.
abstract interface class StripeWindow {
  /// Whether this device can show [method] ('apple_pay', 'google_pay'); everything else always works.
  Future<bool> supports(String method);

  Future<WindowResult> open(Payment payment, StripeAction action);
}
