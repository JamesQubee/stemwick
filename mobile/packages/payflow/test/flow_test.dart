import 'dart:async';

import 'package:payflow/payflow.dart';
import 'package:test/test.dart';

/// A shop that behaves like the real server: one payment per request key.
class FakeShop implements PaymentGateway {
  final Map<String, Payment> byKey = {};
  final List<String> log = [];

  /// Each entry breaks one request: before it reaches the server, or after, when the answer is lost.
  final List<({bool reaches})> breaks = [];
  PaymentState state = PaymentState.created;
  PaymentAction action = const StripeAction('secret');
  String? error;

  Payment _view(String id, String orderId) => Payment(
    id: id,
    orderId: orderId,
    method: 'card',
    state: state,
    amount: 2840,
    currency: 'EUR',
    action: action,
    errorCode: error,
  );

  Future<T> _send<T>(String what, T Function() work) async {
    log.add(what);
    final broken = breaks.isEmpty ? null : breaks.removeAt(0);
    if (broken != null && !broken.reaches) throw const UnknownOutcome();
    final out = work();
    if (broken != null) throw const UnknownOutcome();
    return out;
  }

  @override
  Future<Payment> start({required String orderId, required String method, required String requestKey}) =>
      _send('start', () {
        byKey.putIfAbsent(requestKey, () => _view('p${byKey.length + 1}', orderId));
        return _view(byKey[requestKey]!.id, orderId);
      });

  @override
  Future<Payment> check(String paymentId, {bool now = false}) => _send('check', () => _view(paymentId, 'o1'));

  @override
  Future<Payment> cancel(String paymentId) => _send('cancel', () {
    if (!state.isSecured) state = PaymentState.canceled;
    return _view(paymentId, 'o1');
  });
}

class FakeWindow implements PaymentWindow {
  FutureOr<WindowResult?> Function()? onOpen;
  int opened = 0;
  @override
  Future<WindowResult?> open(Payment payment) async {
    opened++;
    return onOpen == null ? WindowResult.done : await onOpen!();
  }
}

class MemoryStore implements PendingStore {
  PendingPayment? value;
  @override
  Future<PendingPayment?> read() async => value;
  @override
  Future<void> write(PendingPayment? pending) async => value = pending;
}

void main() {
  late FakeShop shop;
  late FakeWindow window;
  late MemoryStore store;
  late List<Duration> waits;

  PaymentFlow flow() => PaymentFlow(
    gateway: shop,
    window: window,
    store: store,
    wait: (d) async {
      waits.add(d);
      await Future<void>.delayed(Duration.zero);
    },
  );

  setUp(() {
    shop = FakeShop();
    window = FakeWindow();
    store = MemoryStore();
    waits = [];
  });

  test('pay, confirm, done; nothing is left behind', () async {
    window.onOpen = () {
      shop.state = PaymentState.paid;
      return WindowResult.done;
    };
    final f = flow();
    final seen = <Type>[];
    f.steps.listen((s) => seen.add(s.runtimeType));
    await f.pay(orderId: 'o1', method: 'card');
    expect((f.step as Finished).succeeded, isTrue);
    expect(store.value, isNull);
    expect(seen.toSet(), {Starting, Waiting, Confirming, Finished});
  });

  test('the window saying "done" is not a result: the flow waits for the server', () async {
    var checks = 0;
    window.onOpen = () => WindowResult.done;
    final f = PaymentFlow(
      gateway: shop,
      window: window,
      store: store,
      wait: (_) async {
        expect((f2!.step), isA<Confirming>());
        if (++checks == 3) shop.state = PaymentState.paid;
      },
    );
    f2 = f;
    await f.pay(orderId: 'o1', method: 'card');
    expect(checks, 3);
    expect((f.step as Finished).succeeded, isTrue);
  });

  test('the window waits for its page, the first step does not', () async {
    window.onOpen = () {
      shop.state = PaymentState.paid;
      return WindowResult.done;
    };
    final page = Completer<void>();
    final f = flow();
    final paying = f.pay(orderId: 'o1', method: 'card', stage: page.future);
    expect(f.step, isA<Starting>());
    await pumpEventQueue();
    expect(window.opened, 0);
    page.complete();
    await paying;
    expect(window.opened, 1);
    expect(f.step, isA<Finished>());
  });

  test('a double tap starts one payment', () async {
    window.onOpen = () {
      shop.state = PaymentState.paid;
      return WindowResult.done;
    };
    final f = flow();
    await Future.wait([for (var i = 0; i < 5; i++) f.pay(orderId: 'o1', method: 'card')]);
    expect(shop.byKey, hasLength(1));
    expect(window.opened, 1);
  });

  for (final reaches in [false, true]) {
    test('connection lost ${reaches ? 'after' : 'before'} the server got the request: one payment', () async {
      shop.breaks.addAll([(reaches: reaches), (reaches: reaches), (reaches: reaches)]);
      window.onOpen = () {
        shop.state = PaymentState.paid;
        return WindowResult.done;
      };
      final f = flow();
      await f.pay(orderId: 'o1', method: 'card');
      expect(shop.log.where((l) => l == 'start'), hasLength(4));
      expect(shop.byKey, hasLength(1));
      expect((f.step as Finished).succeeded, isTrue);
    });
  }

  test('offline for long: not a failure, the key is kept and "try again" continues', () async {
    shop.breaks.addAll(List.filled(6, (reaches: true)));
    final f = flow();
    await f.pay(orderId: 'o1', method: 'card');
    expect((f.step as Broken).code, 'offline');
    expect(store.value, isNotNull);
    shop.state = PaymentState.paid;
    await f.retry();
    await pumpEventQueue();
    expect((f.step as Finished).succeeded, isTrue);
    expect(shop.byKey, hasLength(1));
    expect(waits.first.inMilliseconds, lessThan(waits[3].inMilliseconds));
  });

  test('killed while the payment window was open: the next start finds the result', () async {
    window.onOpen = () => Completer<WindowResult>().future;
    unawaited(flow().pay(orderId: 'o1', method: 'card'));
    await pumpEventQueue();
    expect(store.value?.paymentId, 'p1');
    shop.state = PaymentState.paid;

    final again = flow();
    expect(await again.resume(), 'o1');
    await pumpEventQueue();
    expect((again.step as Finished).succeeded, isTrue);
    expect(store.value, isNull);
    expect(window.opened, 1);
  });

  test('killed before the answer came: the same key finds the same payment', () async {
    store.value = const PendingPayment(orderId: 'o1', method: 'card', requestKey: 'k');
    await shop.start(orderId: 'o1', method: 'card', requestKey: 'k');
    final f = flow();
    await f.resume();
    await pumpEventQueue();
    expect(shop.byKey, hasLength(1));
    // Not paid yet: it waits for the customer and does not push a window at them.
    expect(f.step, isA<Waiting>());
    expect(window.opened, 0);
  });

  test('closed window: still open, and it can be opened again', () async {
    window.onOpen = () => WindowResult.dismissed;
    final f = flow();
    await f.pay(orderId: 'o1', method: 'card');
    expect(f.step, isA<Waiting>());
    window.onOpen = () {
      shop.state = PaymentState.paid;
      return WindowResult.done;
    };
    await f.reopen();
    expect((f.step as Finished).succeeded, isTrue);
  });

  test('closed window although the bank let it through: paid', () async {
    window.onOpen = () {
      shop.state = PaymentState.paid;
      return WindowResult.dismissed;
    };
    final f = flow();
    await f.pay(orderId: 'o1', method: 'card');
    expect((f.step as Finished).succeeded, isTrue);
  });

  test('declined: the reason comes from the server', () async {
    window.onOpen = () {
      shop
        ..state = PaymentState.failed
        ..error = 'insufficient_funds';
      throw const Refused('declined');
    };
    final f = flow();
    await f.pay(orderId: 'o1', method: 'card');
    final end = f.step as Finished;
    expect(end.succeeded, isFalse);
    expect(end.payment.errorCode, 'insufficient_funds');
  });

  test('giving up at the moment the money moved counts as paid', () async {
    window.onOpen = () => WindowResult.dismissed;
    final f = flow();
    await f.pay(orderId: 'o1', method: 'card');
    shop.state = PaymentState.paid;
    await f.abandon();
    expect((f.step as Finished).succeeded, isTrue);
  });

  test('a QR code is watched until it is paid, also through a dead spot', () async {
    shop
      ..action = QrAction('00020101', Uri.parse('https://example.com'))
      ..state = PaymentState.requiresAction;
    window.onOpen = () => null;
    var looks = 0;
    late PaymentFlow f;
    f = PaymentFlow(
      gateway: shop,
      window: window,
      store: store,
      wait: (_) async {
        looks++;
        if (looks == 2) shop.breaks.add((reaches: false));
        if (looks == 4) shop.state = PaymentState.paid;
      },
    );
    await f.pay(orderId: 'o1', method: 'sbp');
    expect(looks, 4);
    expect((f.step as Finished).succeeded, isTrue);
  });

  test('"Continue" tapped twice opens one window', () async {
    window.onOpen = () => WindowResult.dismissed;
    final f = flow();
    await f.pay(orderId: 'o1', method: 'card');
    final answer = Completer<WindowResult>();
    window.onOpen = () => answer.future;
    unawaited(f.reopen());
    unawaited(f.reopen());
    unawaited(f.takeOver((f.step as Waiting).payment));
    await pumpEventQueue();
    expect(window.opened, 2);
    shop.state = PaymentState.paid;
    answer.complete(WindowResult.done);
    await pumpEventQueue();
    expect((f.step as Finished).succeeded, isTrue);
  });

  test('a window that cannot be shown leaves the payment open, and the next try opens it', () async {
    window.onOpen = () => throw StateError('the script did not load');
    final f = flow();
    await f.pay(orderId: 'o1', method: 'card');
    expect(f.step, isA<Waiting>());
    window.onOpen = () {
      shop.state = PaymentState.paid;
      return WindowResult.done;
    };
    await f.reopen();
    expect((f.step as Finished).succeeded, isTrue);
  });

  test('a bank that thinks for days about one order does not block the next', () async {
    shop.state = PaymentState.processing;
    final f = flow();
    unawaited(f.pay(orderId: 'o1', method: 'klarna'));
    await pumpEventQueue(times: 3);
    expect(f.step, isA<Confirming>());
    shop.state = PaymentState.paid;
    await f.pay(orderId: 'o2', method: 'card');
    final end = f.step as Finished;
    expect(end.payment.orderId, 'o2');
  });

  test('an answer for an abandoned flow is ignored', () async {
    final late = Completer<WindowResult>();
    window.onOpen = () => late.future;
    final f = flow();
    unawaited(f.pay(orderId: 'o1', method: 'card'));
    await pumpEventQueue();
    f.reset();
    late.complete(WindowResult.done);
    await pumpEventQueue();
    expect(f.step, isA<Idle>());
  });

  test('a refused start is final and leaves no key', () async {
    final f = PaymentFlow(gateway: _Refusing(), window: window, store: store);
    await f.pay(orderId: 'o1', method: 'card');
    expect((f.step as Broken).code, 'order_closed');
    expect(store.value, isNull);
  });
}

PaymentFlow? f2;

class _Refusing extends FakeShop {
  @override
  Future<Payment> start({required String orderId, required String method, required String requestKey}) async =>
      throw const Refused('order_closed');
}
