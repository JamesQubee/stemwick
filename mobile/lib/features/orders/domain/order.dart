import 'package:payflow/payflow.dart';

import '../../../core/money.dart';
import '../../../core/region.dart';
import '../../bouquet/domain/bouquet.dart';
import '../../bouquet/domain/price_list.dart';

enum OrderKind { shop, plan, classSeat }

enum OrderStatus { open, confirmed, canceled, refunded }

class Order {
  const Order({
    required this.id,
    required this.number,
    required this.kind,
    required this.region,
    required this.total,
    required this.status,
    required this.lines,
    required this.payments,
    required this.createdAt,
    this.detail = const {},
  });

  factory Order.fromJson(Map<String, Object?> json) {
    final currency = json['currency']! as String;
    return Order(
      id: json['id']! as String,
      number: json['number']! as int,
      kind: switch (json['kind']) {
        'plan' => OrderKind.plan,
        'class' => OrderKind.classSeat,
        _ => OrderKind.shop,
      },
      region: Region.parse(json['region']! as String),
      total: Money(json['amount']! as int, currency),
      status: OrderStatus.values.byName(json['status']! as String),
      lines: [
        for (final l in (json['lines']! as List<Object?>).cast<Map<String, Object?>>())
          OrderLine(item: l['item']! as String, qty: l['qty']! as int, unit: Money(l['unit']! as int, currency)),
      ],
      payments: [
        for (final p in (json['payments']! as List<Object?>).cast<Map<String, Object?>>()) Payment.fromJson(p),
      ],
      createdAt: DateTime.parse(json['createdAt']! as String).toLocal(),
      detail: json['detail'] as Map<String, Object?>? ?? const {},
    );
  }

  final String id;
  final int number;
  final OrderKind kind;
  final Region region;
  final Money total;
  final OrderStatus status;
  final List<OrderLine> lines;
  final List<Payment> payments;
  final DateTime createdAt;
  final Map<String, Object?> detail;

  /// The payment that counts for this order, if there is one.
  Payment? get secured => payments.where((p) => p.state.isSecured && !p.surplus).firstOrNull;
  Payment? get latest => payments.lastOrNull;

  WrapPaper get wrap => WrapPaper.values.asNameMap()[detail['wrap']] ?? WrapPaper.kraft;
  Ribbon get ribbon => Ribbon.values.asNameMap()[detail['ribbon']] ?? Ribbon.raspberry;

  /// What stands in the vase for this order.
  Bouquet get bouquet => Bouquet.of(
    switch (kind) {
      OrderKind.shop => {for (final l in lines) ?StemKind.ofItem(l.item): l.qty},
      OrderKind.plan => PlanSize.parse(detail['size']).sample,
      OrderKind.classSeat => const {
        StemKind.anemone: 2,
        StemKind.chamomile: 1,
        StemKind.lavender: 1,
        StemKind.eucalyptus: 1,
      },
    },
    wrap: wrap,
    ribbon: ribbon,
  );
}

/// Sizes of the weekly bouquet, each with an example of what may come.
enum PlanSize {
  s({StemKind.tulip: 4, StemKind.chamomile: 2, StemKind.eucalyptus: 1}),
  m({StemKind.peony: 2, StemKind.anemone: 3, StemKind.chamomile: 2, StemKind.lavender: 2, StemKind.eucalyptus: 2}),
  l({
    StemKind.peony: 4,
    StemKind.anemone: 4,
    StemKind.tulip: 3,
    StemKind.chamomile: 2,
    StemKind.lavender: 2,
    StemKind.eucalyptus: 2,
  });

  const PlanSize(this.sample);
  final Map<StemKind, int> sample;

  String get itemId => 'plan:$name';
  int get stems => sample.values.fold(0, (a, b) => a + b);

  static PlanSize parse(Object? code) => values.asNameMap()[code] ?? m;
}
