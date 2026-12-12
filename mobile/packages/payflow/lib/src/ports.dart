import 'payment.dart';

/// The shop's server.
abstract interface class PaymentGateway {
  /// Starts one attempt. Repeating the call with the same [requestKey] must return the same payment.
  Future<Payment> start({required String orderId, required String method, required String requestKey});

  /// Where the payment stands. [now] asks the server to check with the provider at once.
  Future<Payment> check(String paymentId, {bool now = false});

  Future<Payment> cancel(String paymentId);
}

enum WindowResult {
  /// The customer went through with it. Whether it worked is for the server to say.
  done,

  /// The customer closed the window.
  dismissed,
}

/// Whatever shows the customer something to pay with: a native sheet, a bank page, a QR code.
abstract interface class PaymentWindow {
  /// Returns null if the window is part of the app's own screen and has no moment of closing (a QR
  /// code); the flow then keeps asking the server.
  Future<WindowResult?> open(Payment payment);
}

/// What has to survive the app being killed.
class PendingPayment {
  const PendingPayment({required this.orderId, required this.method, required this.requestKey, this.paymentId});

  factory PendingPayment.fromJson(Map<String, Object?> json) => PendingPayment(
    orderId: json['orderId']! as String,
    method: json['method']! as String,
    requestKey: json['requestKey']! as String,
    paymentId: json['paymentId'] as String?,
  );

  final String orderId;
  final String method;
  final String requestKey;
  final String? paymentId;

  PendingPayment opened(String id) =>
      PendingPayment(orderId: orderId, method: method, requestKey: requestKey, paymentId: id);

  Map<String, Object?> toJson() => {
    'orderId': orderId,
    'method': method,
    'requestKey': requestKey,
    'paymentId': ?paymentId,
  };
}

abstract interface class PendingStore {
  Future<PendingPayment?> read();
  Future<void> write(PendingPayment? pending);
}

/// The request may or may not have reached the server: no connection, a timeout, a 5xx. Safe to repeat
/// with the same key, never safe to treat as "not paid".
class UnknownOutcome implements Exception {
  const UnknownOutcome([this.cause]);
  final Object? cause;
  @override
  String toString() => 'UnknownOutcome($cause)';
}

/// The server understood and said no.
class Refused implements Exception {
  const Refused(this.code, [this.detail = const {}]);
  final String code;
  final Map<String, Object?> detail;
  @override
  String toString() => 'Refused($code)';
}
