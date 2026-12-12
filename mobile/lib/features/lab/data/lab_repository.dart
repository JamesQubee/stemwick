import '../../../core/api.dart';
import '../domain/lab.dart';

class LabRepository {
  const LabRepository(this._api);
  final Api _api;

  Future<List<Books>> books() async => [for (final b in await _api.list('/lab/audit')) Books.fromJson(b)];

  Future<List<Run>> lastRuns() async => [
    for (final r in ((await _api.get('/lab/scenarios'))['last']! as List<Object?>).cast<Json>()) Run.fromJson(r),
  ];

  Future<Run> start(Scenario scenario) async =>
      Run.fromJson(await _api.post('/lab/runs', body: {'scenario': scenario.code}));

  /// Plays the next step if its time has come.
  Future<Run> step(Run run) async => Run.fromJson(await _api.post('/lab/runs/${run.id}/step'));

  Future<void> arm(Fault fault) => _api.post('/lab/faults', body: {'kind': fault.code});
}
