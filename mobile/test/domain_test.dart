import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:stemwick/core/money.dart';
import 'package:stemwick/core/region.dart';
import 'package:stemwick/features/bouquet/domain/bouquet.dart';
import 'package:stemwick/features/bouquet/domain/price_list.dart';
import 'package:stemwick/features/checkout/domain/delivery.dart';

void main() {
  setUpAll(initializeDateFormatting);

  group('money', () {
    String say(int amount, String currency, String lang) =>
        Money(amount, currency).format(lang).replaceAll(RegExp('[  ]'), ' ');

    test('is written the way the reader expects', () {
      expect(say(4730, 'EUR', 'ru'), '47,30 €');
      expect(say(4730, 'EUR', 'en'), '€47.30');
      expect(say(123450, 'USD', 'en'), r'$1,234.50');
      expect(say(234000, 'RUB', 'ru'), '2 340 ₽');
      expect(say(234050, 'RUB', 'ru'), '2 340,50 ₽');
    });

    test('the dong has no minor unit', () => expect(say(662000, 'VND', 'ru'), '662 000 đ'));
    test('a refund carries a minus', () => expect(say(-650, 'EUR', 'ru'), '−6,50 €'));
    test('two currencies cannot be added', () {
      expect(() => const Money(1, 'EUR') + const Money(1, 'USD'), throwsA(isA<AssertionError>()));
    });
  });

  group('bouquet', () {
    test('takes 25 stems and no more', () {
      var b = const Bouquet();
      for (var i = 0; i < 40; i++) {
        b = b.add(StemKind.tulip);
      }
      expect(b.stems, hasLength(Bouquet.maxStems));
      expect(b.isFull, isTrue);
    });

    test('gives up the stem that was added last', () {
      final b = const Bouquet().add(StemKind.peony).add(StemKind.tulip).add(StemKind.peony);
      final last = b.stems.last.id;
      expect(b.removeLast(StemKind.peony).stems.map((s) => s.id), isNot(contains(last)));
      expect(identical(b.removeLast(StemKind.lavender), b), isTrue);
    });

    test('new stems never reuse an id, so the scene cannot confuse them', () {
      final before = Bouquet.of(Preset.garden.counts);
      final after = before.replaceWith(Preset.dusk.counts);
      final ids = {for (final s in before.stems) s.id};
      expect(after.stems.where((s) => ids.contains(s.id)), isEmpty);
    });
  });

  test('the price on the screen is stems, wrapping and delivery', () {
    const prices = PriceList({
      'stem:peony': {'EUR': 650},
      'stem:tulip': {'EUR': 250},
      'extra:wrap': {'EUR': 300},
      'extra:delivery': {'EUR': 590},
      'plan:m': {'EUR': 3400},
    });
    final b = Bouquet.of({StemKind.peony: 2, StemKind.tulip: 3});
    expect(prices.totalOf(b, Region.eu), const Money(2 * 650 + 3 * 250 + 300 + 590, 'EUR'));
    expect(prices.totalOf(const Bouquet(), Region.eu), const Money(0, 'EUR'));
    expect(prices.sells('plan:m', Region.ru), isFalse);
  });

  group('delivery', () {
    test('leaves the florist three hours', () {
      final slots = deliverySlots(DateTime(2026, 12, 12, 11, 30));
      expect(slots.first.code, '2026-12-12T18');
      expect(deliverySlots(DateTime(2026, 12, 12, 11)).first.code, '2026-12-12T14');
      expect(slots, hasLength(6));
    });
    test('goes over to the next day, also at the end of a year', () {
      expect(deliverySlots(DateTime(2026, 12, 31, 16)).first.code, '2027-01-01T10');
    });
    test('survives the trip to the server and back', () {
      final slot = deliverySlots(DateTime(2026, 12, 12, 9)).first;
      expect(DeliverySlot.parse(slot.code), slot);
      expect(DeliverySlot.parse('tomorrow'), isNull);
    });
  });
}
