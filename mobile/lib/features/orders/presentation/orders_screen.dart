import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:payflow/payflow.dart' show PaymentState;

import '../../../app/theme.dart';
import '../../../app/top_bar.dart';
import '../../../shared/texts.dart';
import '../../../shared/trouble.dart';
import '../../bouquet/domain/bouquet.dart';
import '../../bouquet/presentation/flower_thumb.dart';
import '../application/orders_controller.dart';
import '../domain/order.dart';

class OrdersScreen extends ConsumerWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final orders = ref.watch(ordersProvider);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            TopBar(title: t.ordersTitle),
            Expanded(
              child: RefreshIndicator(
                color: Palette.berry,
                onRefresh: () => ref.refresh(ordersProvider.future),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                  children: orders.when(
                    skipLoadingOnReload: true,
                    data: (list) => [
                      for (final o in list) Padding(padding: const EdgeInsets.only(bottom: 10), child: _OrderCard(o)),
                      if (list.isEmpty) const _Empty(),
                    ],
                    error: (_, _) => [
                      const SizedBox(height: 60),
                      Trouble(onRetry: () => ref.invalidate(ordersProvider)),
                    ],
                    loading: () => [const SizedBox(height: 120), const Center(child: CircularProgressIndicator())],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard(this.order);
  final Order order;

  @override
  Widget build(BuildContext context) {
    final (label, color) = _status(context);
    return Material(
      color: Palette.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Palette.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/orders/${order.id}'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Row(
            children: [
              _Posy(order),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_title(context), style: Type.ui(16, weight: 600, color: Palette.ink)),
                    const SizedBox(height: 2),
                    Text(
                      'SW-${order.number} · ${dayLabel(context, order.createdAt)}, ${timeLabel(context, order.createdAt)}',
                      style: Type.ui(13.5, color: Palette.inkDim, digits: true),
                    ),
                    const SizedBox(height: 4),
                    Text(label, style: Type.ui(14, weight: 600, color: color)),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text(context.price(order.total), style: Type.ui(16, weight: 620, color: Palette.ink, digits: true)),
            ],
          ),
        ),
      ),
    );
  }

  String _title(BuildContext context) {
    final t = context.t;
    if (order.kind != OrderKind.shop) return t.item(order.lines.first.item);
    return t.stemCount(order.bouquet.stems.length);
  }

  (String, Color) _status(BuildContext context) {
    final t = context.t;
    return switch (order.status) {
      OrderStatus.open => (t.statusOpen, Palette.honey),
      OrderStatus.canceled => (t.statusCanceled, Palette.inkDim),
      OrderStatus.refunded => (t.statusRefunded, Palette.inkDim),
      OrderStatus.confirmed => switch (order.secured?.state) {
        PaymentState.authorized => (t.statusHeld, Palette.iris),
        PaymentState.partiallyRefunded => (t.statusPart, Palette.leaf),
        _ => (t.statusConfirmed, Palette.leaf),
      },
    };
  }
}

/// The flowers of the order, put together small.
class _Posy extends StatelessWidget {
  const _Posy(this.order);
  final Order order;

  static const _places = [Offset(0, 8), Offset(22, 0), Offset(16, 22)];

  @override
  Widget build(BuildContext context) {
    final kinds = {for (final s in order.bouquet.stems) s.kind}.where((k) => k != StemKind.eucalyptus).take(3).toList();
    return ExcludeSemantics(
      child: SizedBox(
        width: 56,
        height: 56,
        child: Stack(
          children: [
            for (final (i, k) in kinds.indexed)
              Positioned(left: _places[i].dx, top: _places[i].dy, child: FlowerThumb(k, size: 34)),
          ],
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FlowerThumb(StemKind.tulip, size: 88),
          const SizedBox(height: 18),
          Text(t.ordersEmptyTitle, style: text.titleLarge),
          const SizedBox(height: 6),
          Text(t.ordersEmptyBody, style: text.bodyLarge!.copyWith(color: Palette.inkDim)),
          const SizedBox(height: 18),
          FilledButton(onPressed: () => context.go('/'), child: Text(t.ordersEmptyAction)),
        ],
      ),
    );
  }
}
