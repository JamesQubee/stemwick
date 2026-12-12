import 'package:payflow/payflow.dart';

/// Shows payments on this device. Implemented in `presentation`, set in `main()`.
abstract interface class DeviceWindow implements PaymentWindow {
  /// Whether this device can show a wallet ('apple_pay', 'google_pay'); everything else always works.
  Future<bool> supports(String method);
}
