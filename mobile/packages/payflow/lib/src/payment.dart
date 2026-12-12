/// Every state the server can report. The app never works one out for itself.
enum PaymentState {
  created,
  requiresAction('requires_action'),
  processing,
  authorized,
  paid,
  partiallyRefunded('partially_refunded'),
  refunded,
  failed,
  canceled,
  expired;

  const PaymentState([this._code]);
  final String? _code;
  String get code => _code ?? name;

  static PaymentState parse(String code) => values.firstWhere((s) => s.code == code);

  /// The shop has the money, or the bank holds it for the shop.
  bool get isSecured => this == authorized || hasMoney;
  bool get hasMoney => this == paid || this == partiallyRefunded || this == refunded;
  bool get isClosed => this == canceled || this == expired;

  /// Nothing more will happen without a new decision of the customer.
  bool get isFinal => isSecured || isClosed || this == failed;
}

/// What the customer has to do next.
sealed class PaymentAction {
  const PaymentAction();

  static PaymentAction? parse(Map<String, Object?>? json) => switch (json) {
    {'type': 'stripe', 'clientSecret': final String secret} => StripeAction(
      secret,
      customerId: json['customerId'] as String?,
    ),
    {'type': 'qr', 'payload': final String payload, 'url': final String url} => QrAction(payload, Uri.parse(url)),
    {'type': 'sim_card', 'ref': final String ref} => SimulatedCardAction(ref),
    _ => null,
  };
}

/// Stripe's own window: card form, Apple Pay, Google Pay or a bank page.
class StripeAction extends PaymentAction {
  const StripeAction(this.clientSecret, {this.customerId});
  final String clientSecret;
  final String? customerId;
}

/// A code to scan or to open in a bank app.
class QrAction extends PaymentAction {
  const QrAction(this.payload, this.url);
  final String payload;
  final Uri url;
}

/// Stand-in for Stripe when the server runs without a key.
class SimulatedCardAction extends PaymentAction {
  const SimulatedCardAction(this.ref);
  final String ref;
}

class Payment {
  const Payment({
    required this.id,
    required this.orderId,
    required this.method,
    required this.state,
    required this.amount,
    required this.currency,
    this.captured = 0,
    this.refunded = 0,
    this.surplus = false,
    this.action,
    this.errorCode,
    this.expiresAt,
  });

  factory Payment.fromJson(Map<String, Object?> json) => Payment(
    id: json['id']! as String,
    orderId: json['orderId']! as String,
    method: json['method']! as String,
    state: PaymentState.parse(json['state']! as String),
    amount: json['amount']! as int,
    currency: json['currency']! as String,
    captured: json['captured'] as int? ?? 0,
    refunded: json['refunded'] as int? ?? 0,
    surplus: json['surplus'] as bool? ?? false,
    action: PaymentAction.parse(json['action'] as Map<String, Object?>?),
    errorCode: json['errorCode'] as String?,
    expiresAt: DateTime.tryParse(json['expiresAt'] as String? ?? ''),
  );

  final String id;
  final String orderId;
  final String method;
  final PaymentState state;

  /// Minor units.
  final int amount;
  final String currency;
  final int captured;
  final int refunded;

  /// Paid, but not needed any more (the order was already paid or closed): the money goes back.
  final bool surplus;
  final PaymentAction? action;
  final String? errorCode;
  final DateTime? expiresAt;
}
