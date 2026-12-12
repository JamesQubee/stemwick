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

sealed class Placed {
  const Placed();
}

class Ordered extends Placed {
  const Ordered(this.order);
  final Order order;
}

class PriceChanged extends Placed {
  const PriceChanged(this.price);
  final Money price;
}

class SlotGone extends Placed {
  const SlotGone();
}

class CheckoutController extends Notifier<CheckoutDraft> {
  @override
  CheckoutDraft build() => CheckoutDraft(slot: deliverySlots(DateTime.now()).first);

  void chooseSlot(DeliverySlot slot) => state = state.copyWith(slot: slot);
  void write(String note) => state = state.copyWith(note: note);
  void chooseMethod(String method) => state = state.copyWith(method: method);

  /// Turns the bouquet into an order, at the price and the time on the screen. If one of them no longer
  /// holds, shows the new one instead and leaves the decision to the customer.
  Future<Placed> placeOrder() async {
    // The page may have stood open for hours.
    final slots = deliverySlots(DateTime.now());
    if (!slots.contains(state.slot)) {
      state = state.copyWith(slot: slots.first);
      return const SlotGone();
    }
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
      return Ordered(order);
    } on Refused catch (e) {
      if (e.code != 'price_changed') rethrow;
      ref.invalidate(priceListProvider);
      return PriceChanged(Money(e.detail['amount']! as int, region.currency));
    }
  }
}

final checkoutProvider = NotifierProvider<CheckoutController, CheckoutDraft>(CheckoutController.new);
