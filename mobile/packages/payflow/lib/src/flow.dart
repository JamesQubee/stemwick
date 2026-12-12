import 'dart:async';
import 'dart:math';

import 'payment.dart';
import 'ports.dart';

/// Where the customer is.
sealed class FlowStep {
  const FlowStep();
}

class Idle extends FlowStep {
  const Idle();
}

/// The request is on its way. [tries] > 1 means the connection failed and the same request is repeated.
class Starting extends FlowStep {
  const Starting(this.orderId, {this.tries = 1});
  final String orderId;
  final int tries;
}

/// The payment is open and waits for the customer.
class Waiting extends FlowStep {
  const Waiting(this.payment);
  final Payment payment;
}

/// The customer is done, the provider has not confirmed yet.
class Confirming extends FlowStep {
  const Confirming(this.payment, {this.offline = false});
  final Payment payment;
  final bool offline;
}

/// The server has the result: secured, failed or closed.
class Finished extends FlowStep {
  const Finished(this.payment);
  final Payment payment;
  bool get succeeded => payment.state.isSecured && !payment.surplus;
}

/// No result, and repeating will not help.
class Broken extends FlowStep {
  const Broken(this.orderId, this.code, [this.detail = const {}]);
  final String orderId;
  final String code;
  final Map<String, Object?> detail;
}

/// Takes one payment from the button to the result.
///
/// Three rules hold it together:
///  1. The request key is stored before the first request and dropped after the result. Whatever happens
///     in between (double tap, lost connection, killed app), the same key leads to the same payment.
///  2. "The window said it worked" is not a result. Only the server's answer is.
///  3. An unknown outcome is repeated, never shown as a failure: the customer must not pay twice.
class PaymentFlow {
  PaymentFlow({
    required this.gateway,
    required this.window,
    required this.store,
    String Function()? newKey,
    Future<void> Function(Duration)? wait,
    this.maxTries = 6,
  }) : _newKey = newKey ?? _randomKey,
       _wait = wait ?? Future<void>.delayed;

  final PaymentGateway gateway;
  final PaymentWindow window;
  final PendingStore store;
  final int maxTries;
  final String Function() _newKey;
  final Future<void> Function(Duration) _wait;

  final _steps = StreamController<FlowStep>.broadcast(sync: true);
  Stream<FlowStep> get steps => _steps.stream;
  FlowStep get step => _step;
  FlowStep _step = const Idle();

  /// Grows with every new start, so that an answer that comes too late for its flow is ignored.
  int _run = 0;

  bool get busy => step is Starting || step is Confirming;

  /// The payment whose window is open now. A second window for it would be a second chance to pay.
  String? _openFor;

  void _go(int run, FlowStep next) {
    if (run != _run || _steps.isClosed) return;
    _step = next;
    _steps.add(next);
  }

  /// The "Pay" button. A second tap while the first is being worked on does nothing. Another order may
  /// go first: the bank can take days over some payments, and the server watches those by itself.
  ///
  /// The window does not open before [stage] is done, e.g. until the page it belongs to is on the screen.
  Future<void> pay({required String orderId, required String method, Future<void>? stage}) async {
    if (busy && _orderOf(_step) == orderId) return;
    final run = ++_run;
    _go(run, Starting(orderId));
    final pending = PendingPayment(orderId: orderId, method: method, requestKey: _newKey());
    await store.write(pending);
    await _start(run, pending, stage: stage);
  }

  /// After the app was killed or the page reloaded: picks up where it stopped. Returns the order the
  /// customer was paying for, or null if nothing was open.
  Future<String?> resume() async {
    if (_step is! Idle) return null;
    final pending = await store.read();
    if (pending == null) return null;
    final run = ++_run;
    unawaited(_resume(run, pending));
    return pending.orderId;
  }

  Future<void> _resume(int run, PendingPayment pending) async {
    final id = pending.paymentId;
    // Killed before the answer came: the same key finds the payment if it exists.
    if (id == null) return _start(run, pending, openWindow: false);
    _go(run, Starting(pending.orderId));
    final payment = await _ask(run, () => gateway.check(id, now: true), (n) => Starting(pending.orderId, tries: n));
    if (payment != null) await _follow(run, payment, openWindow: false);
  }

  /// Opens the window again after the customer has closed it.
  Future<void> reopen() async {
    if (_step case Waiting(:final payment)) await _follow(_run, payment, openWindow: true);
  }

  /// Continues a payment that the server knows but this flow does not: opened on another device, or
  /// before the app's data was cleared.
  Future<void> takeOver(Payment payment, {bool openWindow = true}) async {
    if (busy || _openFor == payment.id) return;
    final run = ++_run;
    if (openWindow) return _follow(run, payment, openWindow: true);
    _go(run, Waiting(payment));
  }

  /// The app has come back to the front: the customer may have paid in another app meanwhile.
  Future<void> recheck() async {
    if (_step case Waiting(:final payment)) {
      final run = _run;
      try {
        final fresh = await gateway.check(payment.id, now: true);
        if (fresh.state.isFinal) await _finish(run, fresh);
      } on UnknownOutcome {
        // Still waiting; the next check will tell.
      }
    }
  }

  /// The customer gives up on this attempt. If the money has moved in the meantime, that counts.
  Future<void> abandon() async {
    if (_step case Waiting(:final payment)) {
      final run = ++_run;
      _go(run, Confirming(payment));
      final closed = await _ask(run, () => gateway.cancel(payment.id), (_) => Confirming(payment, offline: true));
      if (closed != null) await _finish(run, closed);
    }
  }

  void reset() {
    _run++;
    _openFor = null;
    _go(_run, const Idle());
    unawaited(store.write(null));
  }

  Future<void> close() async {
    _run++;
    await _steps.close();
  }

  Future<void> _start(int run, PendingPayment pending, {bool openWindow = true, Future<void>? stage}) async {
    _go(run, Starting(pending.orderId));
    final payment = await _ask(
      run,
      () => gateway.start(orderId: pending.orderId, method: pending.method, requestKey: pending.requestKey),
      (n) => Starting(pending.orderId, tries: n),
    );
    if (payment == null || run != _run) return;
    await store.write(pending.opened(payment.id));
    if (stage != null) {
      await stage;
      if (run != _run) return;
    }
    await _follow(run, payment, openWindow: openWindow);
  }

  Future<void> _follow(int run, Payment payment, {required bool openWindow}) async {
    if (payment.state.isFinal && payment.state != PaymentState.failed) return _finish(run, payment);
    if (payment.state == PaymentState.processing) return _confirm(run, payment);
    _go(run, Waiting(payment));
    if (!openWindow && payment.action is! QrAction) return;

    if (_openFor == payment.id) return;
    _openFor = payment.id;
    final WindowResult? result;
    try {
      result = await window.open(payment);
    } on Refused catch (e) {
      // The window itself reported a declined card. The server knows the reason; ask it.
      final known = await _ask(
        run,
        () => gateway.check(payment.id, now: true),
        (_) => Confirming(payment, offline: true),
      );
      if (known == null) return;
      if (known.state.isFinal) return _finish(run, known);
      return _go(run, Broken(payment.orderId, e.code, e.detail));
    } on Object {
      // The window could not be shown. The payment stays open and "Continue" tries again.
      _openFor = null;
      return recheck();
    } finally {
      if (_openFor == payment.id) _openFor = null;
    }
    if (run != _run) return;
    switch (result) {
      case WindowResult.done:
        await _confirm(run, payment);
      case WindowResult.dismissed:
        // Closing the window is not an answer either: the bank may have let the payment through.
        await recheck();
      case null:
        await _watch(run, payment);
    }
  }

  /// Asks until there is a result. Starts quickly, then slows down.
  Future<void> _confirm(int run, Payment payment) async {
    var last = payment;
    _go(run, Confirming(last));
    for (var i = 0; run == _run; i++) {
      final fresh = await _ask(run, () => gateway.check(payment.id, now: true), (_) => Confirming(last, offline: true));
      if (fresh == null) return;
      if (fresh.state.isFinal) return _finish(run, fresh);
      last = fresh;
      _go(run, Confirming(last));
      await _wait(Duration(milliseconds: min(400 + i * 300, 4000)));
    }
  }

  /// A QR code on screen: nothing tells the app that it was paid, so it looks every now and then.
  Future<void> _watch(int run, Payment payment) async {
    while (run == _run && _step is Waiting) {
      await _wait(const Duration(milliseconds: 1500));
      if (run != _run) return;
      try {
        final fresh = await gateway.check(payment.id);
        if (fresh.state.isFinal) return await _finish(run, fresh);
      } on UnknownOutcome {
        // No connection: the code stays on screen and the next look may succeed.
      } on Refused catch (e) {
        return _go(run, Broken(payment.orderId, e.code, e.detail));
      }
    }
  }

  Future<void> _finish(int run, Payment payment) async {
    if (run != _run) return;
    await store.write(null);
    _go(run, Finished(payment));
  }

  /// Repeats [request] while the outcome is unknown. Returns null if the flow ended or moved on.
  Future<Payment?> _ask(int run, Future<Payment> Function() request, FlowStep Function(int tries) meanwhile) async {
    for (var n = 1; run == _run; n++) {
      try {
        final payment = await request();
        return run == _run ? payment : null;
      } on Refused catch (e) {
        await store.write(null);
        _go(run, Broken(_orderOf(_step), e.code, e.detail));
        return null;
      } on UnknownOutcome {
        if (n >= maxTries) {
          // The stored key stays: the next start of the app, or the next tap, continues from here.
          _go(run, Broken(_orderOf(_step), 'offline'));
          return null;
        }
        _go(run, meanwhile(n + 1));
        await _wait(Duration(milliseconds: min(500 * (1 << (n - 1)), 8000)));
      }
    }
    return null;
  }

  /// The "Try again" button after [Broken] with code `offline`: same key, same payment.
  Future<void> retry() async {
    if (_step is! Broken) return;
    _step = const Idle();
    // Nothing stored (a payment taken over from elsewhere): step aside and let the server's state speak.
    if (await resume() == null) _go(_run, const Idle());
  }

  static String _orderOf(FlowStep s) => switch (s) {
    Starting(:final orderId) || Broken(:final orderId) => orderId,
    Waiting(:final payment) || Confirming(:final payment) || Finished(:final payment) => payment.orderId,
    Idle() => '',
  };

  static String _randomKey() {
    final r = Random.secure();
    return List.generate(32, (_) => r.nextInt(16).toRadixString(16)).join();
  }
}
