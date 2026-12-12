import '../../../core/api.dart';
import '../domain/flower_class.dart';

class ClassesRepository {
  const ClassesRepository(this._api);
  final Api _api;

  /// The demo builds a timetable for each visitor; the offset makes the evening class an evening here.
  Future<List<ClassSession>> sessions() async => [
    for (final s in await _api.list('/classes?zone=${DateTime.now().timeZoneOffset.inMinutes}'))
      ClassSession.fromJson(s),
  ];

  Future<Map<String, ClassInfo>> infos() async => {
    for (final i in (await _api.open('/catalog') as List<Object?>).cast<Json>())
      if (i['kind'] == 'class') i['id']! as String: ClassInfo.fromJson(i),
  };

  /// Keeps the seat for ten minutes. Refused with `seat_taken` if someone was faster.
  Future<void> hold(String sessionId, int seat) => _api.post('/classes/$sessionId/hold', body: {'seat': seat});

  Future<void> release(String sessionId) => _api.delete('/classes/$sessionId/hold');
}
