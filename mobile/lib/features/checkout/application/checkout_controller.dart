import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:payflow/payflow.dart' show Refused;

import '../../../core/money.dart';
import '../../bouquet/application/bouquet_controller.dart';
import '../../orders/application/orders_controller.dart';
import '../../orders/domain/order.dart';
import '../domain/delivery.dart';

class CheckoutDraft {
  const CheckoutDraft({required this.slot, this.note = '', this.method});
  final DeliverySlot slot;
  final String note;
  final String? method;

  CheckoutDraft copyWith({DeliverySlot? slot, String? note, String? method}) =>
      CheckoutDraft(slot: slot ?? this.slot, note: note ?? this.note, method: method ?? this.method);
}

class CheckoutController extends Notifier<CheckoutDraft> {
  @override
  CheckoutDraft build() => CheckoutDraft(slot: deliverySlots(DateTime.now()).first);

  void chooseSlot(DeliverySlot slot) => state = state.copyWith(slot: slot);
  void write(String note) => state = state.copyWith(note: note);
  void chooseMethod(String method) => state = state.copyWith(method: method);

  /// Turns the bouquet into an order at the price on the screen. If the shop's price has changed
  /// meanwhile, loads the new prices and reports the new sum instead.
  Future<({Order? order, Money? newPrice})> placeOrder() async {
    final region = ref.read(regionProvider);
    final expected = ref.read(bouquetTotalProvider)!;
    try {
      final order = await ref
          .read(ordersRepositoryProvider)
          .createShop(
            bouquet: ref.read(bouquetProvider),
            region: region,
            expected: expected,
            slot: state.slot.code,
            note: state.note,
          );
      ref.invalidate(ordersProvider);
      return (order: order, newPrice: null);
    } on Refused catch (e) {
      if (e.code != 'price_changed') rethrow;
      ref.invalidate(priceListProvider);
      return (order: null, newPrice: Money(e.detail['amount']! as int, region.currency));
    }
  }
}

final checkoutProvider = NotifierProvider<CheckoutController, CheckoutDraft>(CheckoutController.new);
