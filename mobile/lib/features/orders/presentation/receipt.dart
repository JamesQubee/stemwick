import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/money.dart';
import '../../../shared/texts.dart';
import '../../bouquet/domain/bouquet.dart';
import '../../bouquet/domain/price_list.dart';
import '../../bouquet/presentation/flower_thumb.dart';

class Receipt extends StatelessWidget {
  const Receipt({super.key, required this.lines, required this.total, this.returned});

  final List<OrderLine> lines;
  final Money total;
  final Money? returned;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final plain = Type.ui(15.5, color: Palette.ink, digits: true);
    final strong = Type.ui(17, weight: 650, color: Palette.ink, digits: true);
    Widget row(Widget name, String sum, TextStyle style) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: name),
          const SizedBox(width: 12),
          Text(sum, style: style),
        ],
      ),
    );
    final flowers = lines.any((l) => StemKind.ofItem(l.item) != null);
    return Column(
      children: [
        for (final l in lines)
          row(
            Row(
              children: [
                SizedBox(
                  width: flowers ? 34 : 0,
                  child: switch (StemKind.ofItem(l.item)) {
                    final kind? => Align(alignment: Alignment.centerLeft, child: FlowerThumb(kind, size: 26)),
                    null => null,
                  },
                ),
                Expanded(child: Text(l.qty > 1 ? '${t.item(l.item)} × ${l.qty}' : t.item(l.item), style: plain)),
              ],
            ),
            context.price(l.total),
            plain,
          ),
        const Divider(height: 18),
        row(Text(t.total, style: strong), context.price(total), strong),
        if (returned != null && returned!.amount > 0)
          row(
            Text(t.receiptReturned, style: plain),
            context.price(Money(-returned!.amount, returned!.currency)),
            plain.copyWith(color: Palette.leaf),
          ),
      ],
    );
  }
}
