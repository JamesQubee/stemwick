enum EventSource { app, server, provider, webhook, lab }

/// One line of the payment history, as the server wrote it down.
class PaymentEvent {
  const PaymentEvent({
    required this.id,
    required this.at,
    required this.source,
    required this.type,
    this.from,
    this.to,
    this.orderId,
    this.orderNumber,
    this.detail = const {},
  });

  factory PaymentEvent.fromJson(Map<String, Object?> json) => PaymentEvent(
    id: json['id']! as int,
    at: DateTime.parse(json['at']! as String).toLocal(),
    source: EventSource.values.byName(json['source']! as String),
    type: json['type']! as String,
    from: json['from'] as String?,
    to: json['to'] as String?,
    orderId: json['orderId'] as String?,
    orderNumber: json['order'] as int?,
    detail: json['detail'] as Map<String, Object?>? ?? const {},
  );

  final int id;
  final DateTime at;
  final EventSource source;
  final String type;
  final String? from;
  final String? to;
  final String? orderId;
  final int? orderNumber;
  final Map<String, Object?> detail;

  /// The state of the payment changed with this event.
  bool get moved => to != null && from != to;
}
