/// The accidents, in the order the panel shows them.
enum Scenario {
  lostAnswer('lost_answer'),
  threeDs('three_d_secure'),
  declined('declined_then_paid'),
  killed('app_killed'),
  lateWebhook('late_webhook'),
  storm('webhook_storm'),
  price('price_changed'),
  lastSeat('last_seat'),
  renewal('failed_renewal'),
  expired('paid_after_expiry'),
  partial('partial_refund');

  const Scenario(this.code);
  final String code;

  static Scenario? parse(Object? code) => values.where((s) => s.code == code).firstOrNull;
}

/// Accidents for the visitor's own next payment. [seenAs] is the event that tells it has happened.
enum Fault {
  dropAnswer('drop_response', 'answer.lost'),
  delayWebhook('delay_webhook', 'webhook.delayed'),
  repeatWebhook('repeat_webhook', 'webhook.repeated'),
  loseWebhook('lose_webhook', 'webhook.lost');

  const Fault(this.code, this.seenAs);
  final String code;
  final String seenAs;
}

/// The same money counted three ways, for one currency.
class Books {
  const Books({
    required this.currency,
    required this.orders,
    required this.charges,
    required this.shop,
    required this.ledger,
    required this.provider,
    required this.difference,
    required this.ok,
  });

  factory Books.fromJson(Map<String, Object?> json) => Books(
    currency: json['currency']! as String,
    orders: json['orders']! as int,
    charges: json['charges']! as int,
    shop: json['shop']! as int,
    ledger: json['ledger']! as int,
    provider: json['provider']! as int,
    difference: json['difference']! as int,
    ok: json['ok']! as bool,
  );

  final String currency;
  final int orders;
  final int charges;
  final int shop;
  final int ledger;
  final int provider;
  final int difference;
  final bool ok;
}

/// One play of one scenario.
class Run {
  const Run({
    required this.id,
    required this.scenario,
    required this.step,
    required this.steps,
    required this.books,
    this.orderId,
    this.planId,
    this.passed,
  });

  factory Run.fromJson(Map<String, Object?> json) => Run(
    id: json['id']! as String,
    scenario: Scenario.parse(json['scenario'])!,
    step: json['step']! as int,
    steps: (json['steps']! as List<Object?>).length,
    orderId: json['orderId'] as String?,
    planId: json['planId'] as String?,
    passed: json['finishedAt'] == null ? null : json['passed'] == true,
    books: [for (final b in (json['audit']! as List<Object?>).cast<Map<String, Object?>>()) Books.fromJson(b)],
  );

  final String id;
  final Scenario scenario;
  final int step;
  final int steps;
  final String? orderId;
  final String? planId;

  /// Null while it is running.
  final bool? passed;
  final List<Books> books;

  bool get over => passed != null;
}
