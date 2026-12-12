import 'package:flutter_test/flutter_test.dart';
import 'package:payflow/payflow.dart';
import 'package:stemwick/core/money.dart';
import 'package:stemwick/core/region.dart';
import 'package:stemwick/features/orders/domain/order.dart';
import 'package:stemwick/features/orders/domain/phase.dart';

Payment pay(PaymentState state, {String id = 'p1', String order = 'o1', bool surplus = false}) =>
    Payment(id: id, orderId: order, method: 'card', state: state, amount: 2870, currency: 'EUR', surplus: surplus);

Order order(List<Payment> payments, {OrderStatus status = OrderStatus.open}) => Order(
  id: 'o1',
  number: 1001,
  kind: OrderKind.shop,
  region: Region.eu,
  total: const Money(2870, 'EUR'),
  status: status,
  lines: const [],
  payments: payments,
  createdAt: DateTime(2026, 12, 12),
);

void main() {
  test('what the server calls paid is paid, whatever the phone thinks', () {
    final paid = order([pay(PaymentState.paid)], status: OrderStatus.confirmed);
    for (final step in [
      const Idle(),
      const Starting('o1', tries: 3),
      Waiting(pay(PaymentState.requiresAction)),
      Confirming(pay(PaymentState.processing), offline: true),
      Finished(pay(PaymentState.failed)),
      const Broken('o1', 'offline'),
    ]) {
      expect(phaseOf(paid, step), isA<Secured>(), reason: '$step');
    }
  });

  test('a lost connection is "unknown", never "failed"', () {
    expect(phaseOf(order([]), const Broken('o1', 'offline')), isA<Unknown>());
    expect(phaseOf(order([]), const Broken('o1', 'order_closed')), isA<CannotPay>());
  });

  test('a payment for another order does not show up here', () {
    final other = Waiting(pay(PaymentState.requiresAction, order: 'o2'));
    expect(phaseOf(order([]), other), isA<ChooseMethod>());
  });

  test('the server is ahead of a window that is still open', () {
    final step = Waiting(pay(PaymentState.requiresAction));
    expect(phaseOf(order([pay(PaymentState.failed)]), step), isA<Declined>());
    expect(phaseOf(order([pay(PaymentState.requiresAction)]), step), isA<AwaitCustomer>());
  });

  test('a refusal shows at once, even while the order is still being loaded again', () {
    final refused = Finished(pay(PaymentState.failed));
    expect(phaseOf(order([]), refused), isA<Declined>());
    expect(phaseOf(order([pay(PaymentState.requiresAction)]), refused), isA<Declined>());
    final closed = Finished(pay(PaymentState.canceled));
    expect(phaseOf(order([pay(PaymentState.requiresAction)]), closed), isA<ChooseMethod>());
    // Once the order knows more than the flow, the order is right.
    expect(phaseOf(order([pay(PaymentState.paid)], status: OrderStatus.confirmed), refused), isA<Secured>());
  });

  test('money that came too late is shown as sent back, and the order can still be paid', () {
    expect(phaseOf(order([pay(PaymentState.refunded, surplus: true)]), const Idle()), isA<SentBack>());
  });

  test('after a second attempt the first one no longer matters', () {
    final o = order([pay(PaymentState.failed), pay(PaymentState.paid, id: 'p2')], status: OrderStatus.confirmed);
    expect(phaseOf(o, const Idle()), isA<Secured>());
  });

  test('refunds', () {
    expect((phaseOf(order([pay(PaymentState.partiallyRefunded)]), const Idle()) as MoneyReturned).all, isFalse);
    expect((phaseOf(order([pay(PaymentState.refunded)]), const Idle()) as MoneyReturned).all, isTrue);
  });
}
