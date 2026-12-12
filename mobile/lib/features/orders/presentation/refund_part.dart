import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:payflow/payflow.dart' show Refused;

import '../../../app/theme.dart';
import '../../../core/money.dart';
import '../../../core/request_key.dart';
import '../../../shared/pressable.dart';
import '../../../shared/texts.dart';
import '../../bouquet/domain/bouquet.dart';
import '../../checkout/application/payment_controller.dart';
import '../application/orders_controller.dart';
import '../domain/order.dart';

/// "One stem arrived broken": gives the money for it back.
class RefundPart extends ConsumerStatefulWidget {
  const RefundPart({super.key, required this.order});
  final Order order;

  @override
  ConsumerState<RefundPart> createState() => _RefundPartState();
}

class _RefundPartState extends ConsumerState<RefundPart> {
  String? _item;
  bool _busy = false;

  /// Kept until the server has answered, so that pressing again after a lost connection is safe.
  String _key = newRequestKey();

  Future<void> _refund({required bool all}) async {
    setState(() => _busy = true);
    final t = context.t;
    final messenger = ScaffoldMessenger.of(context);
    final before = widget.order.secured!;
    try {
      final after = await ref.read(ordersRepositoryProvider).refund(before.id, item: all ? null : _item, key: _key);
      if (!mounted) return;
      final back = Money(after.refunded - before.refunded, before.currency);
      messenger.showSnackBar(SnackBar(content: Text(t.refundDone(context.price(back)))));
      ref.read(paymentProvider.notifier).clear();
      ref
        ..invalidate(orderProvider(widget.order.id))
        ..invalidate(ordersProvider);
      setState(() {
        _key = newRequestKey();
        _item = null;
      });
    } on Refused catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(switch (e.code) {
            'already_refunded' || 'nothing_to_refund' => t.refundAlready,
            'refund_underway' => t.refundUnderway,
            _ => t.refusedOther('${e.detail['code'] ?? e.code}'),
          }),
        ),
      );
    } on Exception {
      messenger.showSnackBar(SnackBar(content: Text(t.offlineBody)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _choose(String item) => setState(() {
    _item = _item == item ? null : item;
    // Another stem is another request.
    _key = newRequestKey();
  });

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final text = Theme.of(context).textTheme;
    final stems = [
      for (final l in widget.order.lines)
        if (StemKind.ofItem(l.item) != null) l,
    ];
    final line = stems.where((l) => l.item == _item).firstOrNull;
    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t.refundTitle, style: text.titleMedium),
          const SizedBox(height: 4),
          Text(t.refundBody, style: text.bodyMedium!.copyWith(color: Palette.inkDim)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final l in stems)
                ChoicePill(label: t.item(l.item), selected: _item == l.item, onTap: () => _choose(l.item)),
            ],
          ),
          if (line != null) ...[
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _busy ? null : () => _refund(all: false),
              child: Text(t.refundOne(context.price(line.unit))),
            ),
          ],
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(onPressed: _busy ? null : () => _refund(all: true), child: Text(t.refundAll)),
          ),
        ],
      ),
    );
  }
}
