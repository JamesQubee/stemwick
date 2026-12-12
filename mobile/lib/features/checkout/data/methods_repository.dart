import '../../../core/api.dart';
import '../../../core/region.dart';
import '../domain/method.dart';

class MethodsRepository {
  const MethodsRepository(this._api);
  final Api _api;

  Future<List<MethodOffer>> offers(Region region, String kind) async => [
    for (final o in await _api.open('/methods?region=${region.code}&kind=$kind') as List<Object?>)
      MethodOffer.fromJson(o! as Json),
  ];

  /// What the bank answers when the server runs without a Stripe key: good, challenge, declined.
  Future<void> answerCard(String paymentId, String card) => _api.post('/sim/card/$paymentId', body: {'card': card});
}
