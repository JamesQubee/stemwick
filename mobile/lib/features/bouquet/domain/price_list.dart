import '../../../core/money.dart';
import '../../../core/region.dart';
import 'bouquet.dart';

class OrderLine {
  const OrderLine({required this.item, required this.qty, required this.unit});
  final String item;
  final int qty;
  final Money unit;
  Money get total => unit * qty;
}

/// The shop's prices, as the server gave them. The app shows sums, the server charges its own.
class PriceList {
  const PriceList(this._prices);

  final Map<String, Map<String, int>> _prices;

  Money? priceOf(String item, Region region) {
    final amount = _prices[item]?[region.currency];
    return amount == null ? null : Money(amount, region.currency);
  }

  bool sells(String item, Region region) => priceOf(item, region) != null;

  List<OrderLine> linesFor(Bouquet bouquet, Region region) => [
    for (final MapEntry(key: kind, value: qty) in bouquet.counts.entries)
      OrderLine(item: kind.itemId, qty: qty, unit: priceOf(kind.itemId, region)!),
    if (!bouquet.isEmpty)
      for (final extra in const ['extra:wrap', 'extra:delivery'])
        OrderLine(item: extra, qty: 1, unit: priceOf(extra, region)!),
  ];

  Money totalOf(Bouquet bouquet, Region region) =>
      linesFor(bouquet, region).fold(Money(0, region.currency), (sum, l) => sum + l.total);
}
