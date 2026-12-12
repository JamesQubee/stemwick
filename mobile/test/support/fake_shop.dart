import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:payflow/payflow.dart';
import 'package:stemwick/features/checkout/domain/device_window.dart';

typedef Json = Map<String, Object?>;

/// The shop's server, small enough to live in a test: one visitor, cards only, no database.
class FakeShop {
  final orders = <String, Json>{};
  final payments = <String, Json>{};
  final keys = <String, String>{};

  /// The weekly plan, once its first bouquet is paid.
  Json? plan;

  /// Every request that reached the network, e.g. "POST /orders/o1/pay".
  final log = <String>[];

  /// The next requests to a path containing this text get no answer, although the server handles them.
  String? loseAnswersTo;
  int loseCount = 0;

  /// Set to simulate a price change between looking and buying.
  int? peonyNow;

  static const prices = {
    'stem:peony': 650,
    'stem:tulip': 250,
    'stem:anemone': 420,
    'stem:chamomile': 180,
    'stem:lavender': 220,
    'stem:eucalyptus': 260,
    'extra:wrap': 300,
    'extra:delivery': 590,
    'plan:s': 2400,
    'plan:m': 3400,
    'plan:l': 4900,
  };

  late final client = MockClient((request) async {
    final path = request.url.path.replaceFirst('/api', '');
    log.add('${request.method} $path');
    final answer = _handle(request.method, path, request);
    if (loseCount > 0 && path.contains(loseAnswersTo!)) {
      loseCount--;
      throw http.ClientException('connection reset');
    }
    return http.Response.bytes(utf8.encode(jsonEncode(answer.$2)), answer.$1);
  });

  int _priceOf(String item) => item == 'stem:peony' ? peonyNow ?? prices[item]! : prices[item]!;

  (int, Object) _handle(String method, String path, http.Request request) {
    final body = request.body.isEmpty ? const <String, Object?>{} : jsonDecode(request.body) as Json;
    final parts = path.split('/').skip(1).toList();
    return switch ((method, parts)) {
      (_, ['session']) => (200, {'token': 'test'}),
      (_, ['config']) => (
        200,
        {
          'stripe': {'publishableKey': null, 'simulated': true},
          'lab': true,
        },
      ),
      (_, ['catalog']) => (
        200,
        [
          for (final item in prices.keys)
            {
              'id': item,
              'kind': 'stem',
              'data': <String, Object?>{},
              'prices': {'EUR': _priceOf(item)},
            },
        ],
      ),
      (_, ['methods']) => (
        200,
        [
          {'method': 'card', 'hold': false, 'simulated': true},
        ],
      ),
      (_, ['feed']) => (200, <Object>[]),
      ('GET', ['plans']) => (200, [?plan]),
      ('GET', ['plans', _]) => (200, plan!),
      // The card on file stops working here: the next charge fails.
      ('POST', ['plans', _, 'jump']) => (
        200,
        plan = {
          ...plan!,
          'status': 'past_due',
          'overdue': {'amount': plan!['amount']},
        },
      ),
      (_, ['classes']) => (200, <Object>[]),
      ('GET', ['orders']) => (200, [for (final id in orders.keys) _order(id)]),
      ('POST', ['orders']) => _create(body),
      ('GET', ['orders', final id]) => (200, _order(id)),
      ('POST', ['orders', final id, 'pay']) => (200, _start(id, request.headers['idempotency-key']!)),
      ('GET', ['payments', final id]) => (200, payments[id]!),
      _ => (404, {'error': 'not_found'}),
    };
  }

  (int, Object) _create(Json body) {
    final size = body['size'];
    final lines = [
      if (size != null) {'item': 'plan:$size', 'qty': 1, 'unit': prices['plan:$size']},
      if (size == null) ...[
        for (final s in (body['stems']! as List<Object?>).cast<Json>())
          {'item': s['item'], 'qty': s['qty'], 'unit': _priceOf(s['item']! as String)},
        for (final extra in const ['extra:wrap', 'extra:delivery']) {'item': extra, 'qty': 1, 'unit': prices[extra]},
      ],
    ];
    final amount = lines.fold(0, (sum, l) => sum + (l['qty']! as int) * (l['unit']! as int));
    if (amount != body['expected']) {
      return (
        409,
        {
          'error': 'price_changed',
          'detail': {'amount': amount},
        },
      );
    }
    final id = 'order-${orders.length + 1}';
    orders[id] = {
      'id': id,
      'number': 1000 + orders.length + 1,
      'kind': body['kind'],
      'region': 'EU',
      'currency': 'EUR',
      'amount': amount,
      'status': 'open',
      'lines': lines,
      'detail': size == null
          ? {'wrap': body['wrap'], 'ribbon': body['ribbon'], 'slot': body['slot']}
          : {'size': size, 'everyWeeks': body['everyWeeks']},
      'createdAt': '2026-12-12T09:00:00Z',
    };
    return (201, _order(id));
  }

  Json _order(String id) => {
    ...orders[id]!,
    'payments': [
      for (final p in payments.values)
        if (p['orderId'] == id) p,
    ],
  };

  Json _start(String orderId, String key) {
    final known = keys[key];
    if (known != null) return payments[known]!;
    final id = keys[key] = 'payment-${payments.length + 1}';
    return payments[id] = {
      'id': id,
      'orderId': orderId,
      'method': 'card',
      'state': 'requires_action',
      'amount': orders[orderId]!['amount'],
      'currency': 'EUR',
      'captured': 0,
      'refunded': 0,
      'surplus': false,
      'action': {'type': 'sim_card', 'ref': id},
      'errorCode': null,
    };
  }

  /// The bank decides.
  void settle(String paymentId, {required bool good}) {
    final p = payments[paymentId]!;
    payments[paymentId] = {
      ...p,
      'state': good ? 'paid' : 'failed',
      'captured': good ? p['amount'] : 0,
      'errorCode': good ? null : 'insufficient_funds',
      'action': null,
    };
    if (!good) return;
    final order = orders[p['orderId']]!..['status'] = 'confirmed';
    if (order['kind'] != 'plan') return;
    final detail = order['detail']! as Json;
    plan = {
      'id': 'plan-1',
      'orderId': order['id'],
      'size': detail['size'],
      'everyWeeks': detail['everyWeeks'],
      'amount': order['amount'],
      'currency': 'EUR',
      'status': 'active',
      'nextChargeAt': '2026-12-19T09:00:00Z',
      'card': 'Visa •••• 4242',
    };
  }
}

/// The customer in front of the payment window.
class FakeWindow implements DeviceWindow {
  FakeWindow(this.shop, this.answers);
  final FakeShop shop;

  /// What the bank says to each payment in turn; null means the customer closes the window.
  final List<bool?> answers;
  int opened = 0;

  @override
  Future<bool> supports(String method) async => false;

  @override
  Future<WindowResult?> open(Payment payment) async {
    final answer = answers[opened++];
    if (answer == null) return WindowResult.dismissed;
    shop.settle(payment.id, good: answer);
    return WindowResult.done;
  }
}
