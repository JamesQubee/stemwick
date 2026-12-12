import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/money.dart';
import '../../../shared/texts.dart';
import '../application/lab_controller.dart';
import '../domain/lab.dart';
import 'lab_panel.dart';

/// Orders, charges and the difference between three sets of books. Whatever is broken below, the
/// first two have to stay equal and the third has to stay zero.
class MoneyCount extends ConsumerWidget {
  const MoneyCount({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final books = ref.watch(booksProvider).value ?? const <Books>[];
    final orders = books.fold(0, (n, b) => n + b.orders);
    final charges = books.fold(0, (n, b) => n + b.charges);
    final off = books.where((b) => b.difference != 0).firstOrNull;
    final ok = books.every((b) => b.ok);
    String sum(int amount, String currency) => context.price(Money(amount, currency));
    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        decoration: BoxDecoration(
          color: Palette.stageRaised,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: ok ? Palette.stageLine : Palette.berryLight, width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Figure(value: '$orders', label: t.labOrders, color: Palette.onStage),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Figure(
                    value: '$charges',
                    label: t.labCharges,
                    color: charges == orders ? Palette.onStage : Palette.berryLight,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Figure(
                    value: off == null ? '0' : sum(off.difference, off.currency),
                    label: t.labDifference,
                    color: off == null ? Palette.leafLight : Palette.berryLight,
                  ),
                ),
              ],
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 260),
              alignment: Alignment.topLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (books.isNotEmpty) const SizedBox(height: 10),
                  for (final b in books)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        t.labBooks(sum(b.shop, b.currency), sum(b.ledger, b.currency), sum(b.provider, b.currency)),
                        style: Type.ui(14, color: Palette.onStageDim, digits: true),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
