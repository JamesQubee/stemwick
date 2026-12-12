import '../../../core/money.dart';
import '../../orders/domain/order.dart' show PlanSize;

enum PlanStatus {
  incomplete,
  active,
  pastDue,
  paused,
  canceled;

  static PlanStatus parse(Object? code) => switch (code) {
    'active' => active,
    'past_due' => pastDue,
    'paused' => paused,
    'canceled' => canceled,
    _ => incomplete,
  };
}

/// What the customer can do with a plan.
enum PlanAction { skip, pause, resume, cancel }

class PlanBill {
  const PlanBill({required this.id, required this.amount, required this.paid, required this.at});
  final String id;
  final Money amount;
  final bool paid;
  final DateTime at;
}

/// Weekly flowers, as the billing company sees them.
class Plan {
  const Plan({
    required this.id,
    required this.orderId,
    required this.size,
    required this.everyWeeks,
    required this.price,
    required this.status,
    required this.skipped,
    this.nextChargeAt,
    this.card,
    this.busy = false,
    this.bills = const [],
    this.overdue,
  });

  factory Plan.fromJson(Map<String, Object?> json) {
    final currency = json['currency']! as String;
    DateTime? time(Object? v) => v is String ? DateTime.parse(v).toLocal() : null;
    final overdue = json['overdue'] as Map<String, Object?>?;
    return Plan(
      id: json['id']! as String,
      orderId: json['orderId']! as String,
      size: PlanSize.parse(json['size']),
      everyWeeks: json['everyWeeks']! as int,
      price: Money(json['amount']! as int, currency),
      status: PlanStatus.parse(json['status']),
      skipped: json['skipped'] == true,
      nextChargeAt: time(json['nextChargeAt']),
      card: json['card'] as String?,
      busy: json['busy'] == true,
      bills: [
        for (final b in (json['bills'] as List<Object?>? ?? const []).cast<Map<String, Object?>>())
          PlanBill(
            id: b['id']! as String,
            amount: Money(b['amount']! as int, currency),
            paid: b['status'] == 'paid',
            at: time(b['at'])!,
          ),
      ],
      overdue: overdue == null ? null : Money(overdue['amount']! as int, currency),
    );
  }

  final String id;
  final String orderId;
  final PlanSize size;
  final int everyWeeks;
  final Money price;
  final PlanStatus status;

  /// The customer does not want the next delivery.
  final bool skipped;
  final DateTime? nextChargeAt;
  final String? card;

  /// The lab is moving this plan's clock.
  final bool busy;
  final List<PlanBill> bills;
  final Money? overdue;

  bool get running => status != PlanStatus.canceled && status != PlanStatus.incomplete;

  /// The test card that says no to every charge.
  bool get cardWillFail => card?.endsWith('0341') ?? false;
}
