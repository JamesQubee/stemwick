import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:payflow/payflow.dart';

import '../../../core/money.dart';
import '../../../shared/sheet_page.dart';
import '../../../shared/texts.dart';
import '../../../shared/trouble.dart';
import '../../bouquet/domain/bouquet.dart';
import '../../bouquet/presentation/bouquet_stage.dart';
import '../../bouquet/presentation/flower_engine/scene.dart';
import '../../checkout/application/payment_controller.dart';
import '../application/orders_controller.dart';
import '../domain/order.dart';
import '../domain/phase.dart';
import 'event_line.dart';
import 'phase_panel.dart';
import 'receipt.dart';
import 'refund_part.dart';

/// One order from "Pay" to the last refund. The flowers above and the paper below always tell the
/// same story, because both are drawn from the same [Phase].
class OrderScreen extends ConsumerStatefulWidget {
  const OrderScreen(this.id, {super.key});
  final String id;

  @override
  ConsumerState<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends ConsumerState<OrderScreen> {
  /// Kept, because the stage compares lists by identity and would plant the bouquet anew every poll.
  List<Stem>? _stems;

  void _catchUp(Order? order) {
    final step = ref.read(paymentProvider);
    if (order?.secured != null && step is Waiting && step.payment.orderId == widget.id) {
      unawaited(ref.read(paymentProvider.notifier).recheck());
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    ref.listen(orderProvider(widget.id), (_, next) => _catchUp(next.value));
    final loaded = ref.watch(orderProvider(widget.id));
    final step = ref.watch(paymentProvider);

    // An order that has just been placed is already here: the bouquet stays on the screen without a gap.
    final order = loaded.value ?? ref.read(ordersRepositoryProvider).seen(widget.id);
    if (order == null) {
      return SheetPage(
        stage: const SizedBox.expand(),
        children: [
          const SizedBox(height: 40),
          if (loaded.hasError)
            Trouble(onRetry: () => ref.invalidate(orderProvider(widget.id)))
          else
            const Center(child: CircularProgressIndicator()),
        ],
      );
    }

    final phase = phaseOf(order, step);
    final open = phase is AwaitCustomer || phase is ChooseMethod;
    return SheetPage(
      title: t.orderNumber(order.number),
      stageShare: switch (phase) {
        AwaitCustomer(:final payment) when payment.action is QrAction => .3,
        ChooseMethod() => .34,
        Secured() => .5,
        _ => .42,
      },
      stage: BouquetStage(
        stems: _stems ??= order.bouquet.stems,
        wrap: order.wrap,
        ribbon: order.ribbon,
        mood: moodOf(phase),
        settled: true,
      ),
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          layoutBuilder: (current, previous) =>
              Stack(alignment: Alignment.topCenter, children: [...previous, ?current]),
          child: PhasePanel(key: ValueKey(phase.runtimeType), order: order, phase: phase),
        ),
        if (!open) ...[
          const SizedBox(height: 28),
          Receipt(
            lines: order.lines,
            total: order.total,
            returned: Money(order.secured?.refunded ?? 0, order.total.currency),
          ),
        ],
        if (order.kind == OrderKind.shop && order.secured != null && order.secured!.state != PaymentState.refunded)
          RefundPart(order: order),
        _History(order.id),
      ],
    );
  }
}

/// The payment, in the language of flowers.
BouquetMood moodOf(Phase phase) => switch (phase) {
  Opening() || AwaitCustomer() || AskingBank() || Unknown() => BouquetMood.breathing,
  Secured() => BouquetMood.celebrating,
  MoneyReturned(all: false) => BouquetMood.wrapped,
  Declined() || SentBack() => BouquetMood.hurt,
  _ => BouquetMood.calm,
};

class _History extends ConsumerWidget {
  const _History(this.orderId);
  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final events = ref.watch(orderEventsProvider(orderId)).value ?? const [];
    if (events.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.t.historyTitle, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final (i, e) in events.indexed)
            EventLine(e, key: ValueKey(e.id), first: i == 0, last: i == events.length - 1),
        ],
      ),
    );
  }
}
