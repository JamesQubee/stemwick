import '../../../core/api.dart';
import '../domain/plan.dart';

enum PlanAction { skip, pause, resume, cancel }

class PlansRepository {
  const PlansRepository(this._api);
  final Api _api;

  /// The plan that is running now, with its bills; null if there is none.
  Future<Plan?> current() async {
    for (final json in await _api.list('/plans')) {
      final plan = Plan.fromJson(json);
      if (plan.running) return byId(plan.id);
    }
    return null;
  }

  Future<Plan> byId(String id) async => Plan.fromJson(await _api.get('/plans/$id'));

  Future<void> change(String id, PlanAction action) => _api.post('/plans/$id/${action.name}');

  /// Lab: moves this plan's clock past the next charge.
  Future<void> jump(String id) => _api.post('/plans/$id/jump');

  Future<void> useCard(String id, {required bool good}) =>
      _api.post('/plans/$id/card', body: {'card': good ? 'good' : 'declining'});

  Future<void> payOverdue(String id) => _api.post('/plans/$id/pay-overdue');
}
