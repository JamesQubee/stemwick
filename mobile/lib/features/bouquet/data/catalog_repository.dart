import '../../../core/api.dart';
import '../domain/price_list.dart';

class CatalogRepository {
  const CatalogRepository(this._api);
  final Api _api;

  Future<PriceList> load() async {
    final items = (await _api.open('/catalog') as List<Object?>).cast<Json>();
    return PriceList({
      for (final i in items) i['id']! as String: (i['prices']! as Json).map((k, v) => MapEntry(k, v! as int)),
    });
  }
}
