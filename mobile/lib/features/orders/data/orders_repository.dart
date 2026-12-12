import 'package:payflow/payflow.dart';

import '../../../core/api.dart';
import '../../../core/money.dart';
import '../../../core/region.dart';
import '../../bouquet/domain/bouquet.dart';
import '../domain/event.dart';
import '../domain/order.dart';

class OrdersRepository {
  OrdersRepository(this._api);
  final Api _api;
  final _seen = <String, Order>{};

  /// The order as it last arrived: something to show while the server is being asked again.
  Order? seen(String id) => _seen[id];

  Order _read(Json json) {
    final order = Order.fromJson(json);
    return _seen[order.id] = order;
  }

  Future<List<Order>> all() async => [for (final o in await _api.list('/orders')) _read(o)];

  Future<Order> byId(String id) async => _read(await _api.get('/orders/$id'));

  /// [expected] is what the customer saw. The server compares it with its own price and refuses with
  /// `price_changed` if they differ.
  Future<Order> createShop({
    required Bouquet bouquet,
    required Region region,
    required Money expected,
    required String slot,
    String note = '',
  }) => _create(region, expected, {
    'kind': 'shop',
    'stems': [
      for (final MapEntry(key: kind, value: qty) in bouquet.counts.entries) {'item': kind.itemId, 'qty': qty},
    ],
    'wrap': bouquet.wrap.name,
    'ribbon': bouquet.ribbon.name,
    'note': note,
    'slot': slot,
  });

  Future<Order> createPlan({
    required Region region,
    required Money expected,
    required PlanSize size,
    required int everyWeeks,
  }) => _create(region, expected, {'kind': 'plan', 'size': size.name, 'everyWeeks': everyWeeks});

  Future<Order> createSeat({
    required Region region,
    required Money expected,
    required String sessionId,
    required int seat,
  }) => _create(region, expected, {'kind': 'class', 'sessionId': sessionId, 'seat': seat});

  Future<Order> _create(Region region, Money expected, Json rest) async =>
      _read(await _api.post('/orders', body: {'region': region.code, 'expected': expected.amount, ...rest}));

  Future<Payment> refund(String paymentId, {String? item, required String key}) async => Payment.fromJson(
    await _api.post('/payments/$paymentId/refund', body: {'reason': 'wilted', 'item': ?item}, key: key),
  );

  /// True if the deposit went back, false if the workshop keeps it.
  Future<bool> cancelBooking(String orderId, {required String key}) async =>
      (await _api.post('/orders/$orderId/cancel-booking', key: key))['deposit'] == 'returned';

  Future<List<PaymentEvent>> events({int after = 0, String? orderId}) async => [
    for (final e in await _api.list('/feed?after=$after${orderId == null ? '' : '&order=$orderId'}'))
      PaymentEvent.fromJson(e),
  ];
}
