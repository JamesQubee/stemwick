import 'package:flutter/foundation.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:material_ui/material_ui.dart';
import 'package:payflow/payflow.dart';

import '../../../../app/theme.dart';
import 'stripe_window.dart';

StripeWindow makeStripeWindow({required String publishableKey, required GlobalKey<NavigatorState> navigator}) =>
    NativeStripeWindow(publishableKey);

const _country = {'EUR': 'NL', 'USD': 'US'};

/// The payment sheet for cards and bank pages; Apple Pay and Google Pay without a detour through it.
class NativeStripeWindow implements StripeWindow {
  NativeStripeWindow(this._publishableKey);
  final String _publishableKey;
  Future<void>? _ready;

  Future<void> _prepare() async {
    Stripe.publishableKey = _publishableKey;
    Stripe.merchantIdentifier = 'merchant.app.stemwick.shop';
    Stripe.urlScheme = 'stemwick';
    try {
      await (_ready ??= Stripe.instance.applySettings());
    } on Object {
      // A failure must not be remembered, or the next try would fail without trying.
      _ready = null;
      rethrow;
    }
  }

  @override
  Future<bool> supports(String method) async {
    final here = switch (method) {
      'apple_pay' => defaultTargetPlatform == TargetPlatform.iOS,
      'google_pay' => defaultTargetPlatform == TargetPlatform.android,
      _ => true,
    };
    if (!here || !method.endsWith('_pay')) return here;
    try {
      await _prepare();
      return await Stripe.instance.isPlatformPaySupported(
        googlePay: const IsGooglePaySupportedParams(testEnv: true, existingPaymentMethodRequired: false),
      );
    } on Exception {
      // Cards must stay on offer when the wallet cannot be asked.
      return false;
    }
  }

  @override
  Future<WindowResult> open(Payment payment, StripeAction action) async {
    await _prepare();
    try {
      switch (payment.method) {
        case 'apple_pay':
          await Stripe.instance.confirmPlatformPayPaymentIntent(
            clientSecret: action.clientSecret,
            confirmParams: PlatformPayConfirmParams.applePay(
              applePay: ApplePayParams(
                merchantCountryCode: _country[payment.currency]!,
                currencyCode: payment.currency,
                cartItems: [ApplePayCartSummaryItem.immediate(label: 'Stemwick', amount: _decimal(payment))],
              ),
            ),
          );
        case 'google_pay':
          await Stripe.instance.confirmPlatformPayPaymentIntent(
            clientSecret: action.clientSecret,
            confirmParams: PlatformPayConfirmParams.googlePay(
              googlePay: GooglePayParams(
                testEnv: true,
                merchantName: 'Stemwick',
                merchantCountryCode: _country[payment.currency]!,
                currencyCode: payment.currency,
                amount: payment.amount,
              ),
            ),
          );
        default:
          await Stripe.instance.initPaymentSheet(
            paymentSheetParameters: SetupPaymentSheetParameters(
              paymentIntentClientSecret: action.clientSecret,
              merchantDisplayName: 'Stemwick',
              returnURL: 'stemwick://stripe-redirect',
              style: ThemeMode.light,
              appearance: const PaymentSheetAppearance(
                colors: PaymentSheetAppearanceColors(
                  primary: Palette.berry,
                  background: Palette.paper,
                  componentBackground: Palette.card,
                ),
                shapes: PaymentSheetShape(borderRadius: 14),
              ),
            ),
          );
          await Stripe.instance.presentPaymentSheet();
      }
      return WindowResult.done;
    } on StripeException catch (e) {
      if (e.error.code == FailureCode.Canceled) return WindowResult.dismissed;
      throw Refused(e.error.declineCode ?? e.error.stripeErrorCode ?? 'declined');
    }
  }

  static String _decimal(Payment p) => (p.amount / 100).toStringAsFixed(2);
}
