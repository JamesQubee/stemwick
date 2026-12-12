import 'dart:convert';

import 'package:payflow/payflow.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/api.dart';

class HttpPaymentGateway implements PaymentGateway {
  const HttpPaymentGateway(this._api);
  final Api _api;

  @override
  Future<Payment> start({required String orderId, required String method, required String requestKey}) async =>
      Payment.fromJson(await _api.post('/orders/$orderId/pay', body: {'method': method}, key: requestKey));

  @override
  Future<Payment> check(String paymentId, {bool now = false}) async =>
      Payment.fromJson(await _api.get('/payments/$paymentId${now ? '?now=1' : ''}'));

  @override
  Future<Payment> cancel(String paymentId) async => Payment.fromJson(await _api.post('/payments/$paymentId/cancel'));
}

/// Keeps the open payment on the device, so that it survives the app being killed.
class PrefsPendingStore implements PendingStore {
  const PrefsPendingStore(this._prefs);
  final SharedPreferences _prefs;
  static const _key = 'pending_payment';

  @override
  Future<PendingPayment?> read() async {
    final saved = _prefs.getString(_key);
    if (saved == null) return null;
    try {
      return PendingPayment.fromJson(jsonDecode(saved) as Map<String, Object?>);
    } on Object {
      // Written by an older version of the app.
      await _prefs.remove(_key);
      return null;
    }
  }

  @override
  Future<void> write(PendingPayment? pending) async {
    if (pending == null) {
      await _prefs.remove(_key);
    } else {
      await _prefs.setString(_key, jsonEncode(pending.toJson()));
    }
  }
}
