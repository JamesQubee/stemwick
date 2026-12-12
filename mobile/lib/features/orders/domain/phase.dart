import 'package:payflow/payflow.dart';

import 'order.dart';

/// What the order screen shows. Worked out from what the server knows and where the flow stands.
sealed class Phase {
  const Phase();
}

class ChooseMethod extends Phase {
  const ChooseMethod({this.after});

  /// The closed attempt before this one, if the customer should hear about it.
  final Payment? after;
}

class Opening extends Phase {
  const Opening(this.tries);
  final int tries;
}

class AwaitCustomer extends Phase {
  const AwaitCustomer(this.payment);
  final Payment payment;
}

class AskingBank extends Phase {
  const AskingBank({this.offline = false});
  final bool offline;
}

class Declined extends Phase {
  const Declined(this.payment);
  final Payment payment;
}

class Secured extends Phase {
  const Secured(this.payment);
  final Payment payment;
}

/// Paid too late; the money goes back and the order is still open.
class SentBack extends Phase {
  const SentBack(this.payment);
  final Payment payment;
}

class MoneyReturned extends Phase {
  const MoneyReturned(this.payment, {required this.all});
  final Payment payment;
  final bool all;
}

class BookingCanceled extends Phase {
  const BookingCanceled();
}

class Unknown extends Phase {
  const Unknown();
}

class CannotPay extends Phase {
  const CannotPay(this.code, [this.detail = const {}]);
  final String code;
  final Map<String, Object?> detail;
}

Phase phaseOf(Order order, FlowStep step) {
  // Money first: once the server says it is paid, nothing the phone thinks matters.
  if (order.status == OrderStatus.canceled) return const BookingCanceled();
  final secured = order.secured;
  if (secured != null) {
    return switch (secured.state) {
      PaymentState.refunded => MoneyReturned(secured, all: true),
      PaymentState.partiallyRefunded => MoneyReturned(secured, all: false),
      _ => Secured(secured),
    };
  }

  switch (step) {
    case Starting(:final orderId, :final tries) when orderId == order.id:
      return Opening(tries);
    case Waiting(:final payment) when payment.orderId == order.id:
      // The lab or another device may have moved this payment on.
      final known = order.payments.where((p) => p.id == payment.id).firstOrNull;
      return known != null && known.state.isFinal ? _fromServer(order) : AwaitCustomer(payment);
    case Confirming(:final payment, :final offline) when payment.orderId == order.id:
      return AskingBank(offline: offline);
    case Broken(:final orderId, :final code, :final detail) when orderId == order.id:
      return code == 'offline' ? const Unknown() : CannotPay(code, detail);
    case Finished(:final payment) when payment.orderId == order.id:
      // The flow knows before the order has been loaded again.
      final known = order.payments.where((p) => p.id == payment.id).firstOrNull;
      if (known != null && known.state.isFinal) return _fromServer(order);
      return payment.state.isSecured && !payment.surplus ? Secured(payment) : _after(payment);
    default:
      return _fromServer(order);
  }
}

Phase _fromServer(Order order) => switch (order.latest) {
  null => const ChooseMethod(),
  final last => _after(last),
};

Phase _after(Payment last) {
  if (last.surplus) return SentBack(last);
  return switch (last.state) {
    PaymentState.failed => Declined(last),
    PaymentState.processing => const AskingBank(),
    PaymentState.created || PaymentState.requiresAction => AwaitCustomer(last),
    PaymentState.canceled || PaymentState.expired => ChooseMethod(after: last),
    _ => const ChooseMethod(),
  };
}
