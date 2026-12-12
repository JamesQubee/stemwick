import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/services.dart';
import '../../../core/money.dart';
import '../../../core/region.dart';
import '../data/catalog_repository.dart';
import '../domain/bouquet.dart';
import '../domain/price_list.dart';

final priceListProvider = FutureProvider<PriceList>((ref) => CatalogRepository(ref.watch(apiProvider)).load());

class BouquetController extends Notifier<Bouquet> {
  @override
  Bouquet build() => Bouquet.of(const {StemKind.peony: 2, StemKind.anemone: 1, StemKind.eucalyptus: 1});

  void add(StemKind kind) => state = state.add(kind);
  void removeLast(StemKind kind) => state = state.removeLast(kind);
  void removeStem(int id) => state = state.removeStem(id);
  void use(Preset preset) => state = state.replaceWith(preset.counts);
  void dress({WrapPaper? wrap, Ribbon? ribbon}) => state = state.dressed(wrap: wrap, ribbon: ribbon);
}

final bouquetProvider = NotifierProvider<BouquetController, Bouquet>(BouquetController.new);

class RegionController extends Notifier<Region> {
  @override
  Region build() => Region.eu;
  void choose(Region region) => state = region;
}

final regionProvider = NotifierProvider<RegionController, Region>(RegionController.new);

/// Null while prices are loading.
final bouquetTotalProvider = Provider<Money?>((ref) {
  final prices = ref.watch(priceListProvider).value;
  return prices?.totalOf(ref.watch(bouquetProvider), ref.watch(regionProvider));
});
