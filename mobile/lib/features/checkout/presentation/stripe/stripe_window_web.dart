import 'package:flutter_stripe_web/flutter_stripe_web.dart';
import 'package:material_ui/material_ui.dart';
import 'package:payflow/payflow.dart';

import '../../../../app/theme.dart';
import '../../../../core/money.dart';
import '../../../../shared/texts.dart';
import 'stripe_window.dart';

StripeWindow makeStripeWindow({required String publishableKey, required GlobalKey<NavigatorState> navigator}) =>
    WebStripeWindow(publishableKey, navigator);

/// Stripe's Payment Element inside the app's own sheet. Card numbers stay in Stripe's frame.
class WebStripeWindow implements StripeWindow {
  WebStripeWindow(this._publishableKey, this._navigator);
  final String _publishableKey;
  final GlobalKey<NavigatorState> _navigator;
  Future<void>? _ready;

  Future<void> _prepare() async {
    try {
      await (_ready ??= WebStripe.instance.initialise(publishableKey: _publishableKey));
    } on Object {
      // Stripe's script did not load. Not remembered, so that the next try loads it again.
      _ready = null;
      rethrow;
    }
  }

  /// The element offers Apple Pay and Google Pay by itself where the browser has them.
  @override
  Future<bool> supports(String method) async => !method.endsWith('_pay');

  @override
  Future<WindowResult> open(Payment payment, StripeAction action) async {
    await _prepare();
    final context = _navigator.currentContext;
    if (context == null || !context.mounted) return WindowResult.dismissed;
    final paid = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Palette.paper,
      builder: (_) => _PaymentElementSheet(payment, action),
    );
    return paid ?? false ? WindowResult.done : WindowResult.dismissed;
  }
}

class _PaymentElementSheet extends StatefulWidget {
  const _PaymentElementSheet(this.payment, this.action);
  final Payment payment;
  final StripeAction action;

  @override
  State<_PaymentElementSheet> createState() => _PaymentElementSheetState();
}

class _PaymentElementSheetState extends State<_PaymentElementSheet> {
  bool _complete = false;
  bool _busy = false;
  String? _error;

  Future<void> _pay() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await WebStripe.instance.confirmPaymentElement(
        ConfirmPaymentElementOptions(
          confirmParams: ConfirmPaymentParams(
            return_url: Uri.base.resolve('/orders/${widget.payment.orderId}').toString(),
          ),
          redirect: PaymentConfirmationRedirect.ifRequired,
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } on Object catch (e) {
      // A refused card: Stripe's frame stays open, the customer can type another one.
      if (mounted) setState(() => _error = _messageOf(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static String _messageOf(Object e) {
    final text = '$e';
    final message = RegExp(r'message: ([^,)}]+)').firstMatch(text)?.group(1);
    return message ?? text;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final amount = Money(widget.payment.amount, widget.payment.currency);
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 22, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(t.method(widget.payment.method), style: Theme.of(context).textTheme.titleLarge)),
                Text('Stripe, ${t.tagTest}', style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
            const SizedBox(height: 16),
            PaymentElement(
              clientSecret: widget.action.clientSecret,
              layout: PaymentElementLayout.accordion,
              onCardChanged: (d) => setState(() => _complete = d?.complete ?? false),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: Type.ui(15, weight: 550, color: Palette.berry)),
            ],
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _complete && !_busy ? _pay : null,
              child: _busy
                  ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                  : Text(t.payAmount(context.price(amount))),
            ),
          ],
        ),
      ),
    );
  }
}
