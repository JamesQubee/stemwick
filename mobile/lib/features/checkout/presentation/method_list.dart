import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../shared/texts.dart';
import '../domain/method.dart';

/// Ways to pay. Picking one is a choice, not yet a payment.
class MethodList extends StatelessWidget {
  const MethodList({super.key, required this.offers, required this.chosen, required this.onChoose});

  final List<MethodOffer> offers;
  final String? chosen;
  final ValueChanged<String> onChoose;

  @override
  Widget build(BuildContext context) => Material(
    color: Palette.card,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: Palette.line),
    ),
    clipBehavior: Clip.antiAlias,
    child: RadioGroup<String>(
      groupValue: chosen,
      onChanged: (v) => v == null ? null : onChoose(v),
      child: Column(
        children: [
          for (final (i, o) in offers.indexed) ...[
            if (i > 0) const Divider(indent: 62),
            InkWell(
              onTap: () => onChoose(o.code),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 58),
                child: Row(
                  children: [
                    const SizedBox(width: 14),
                    SizedBox(width: 34, child: _Mark(o.code)),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(context.t.method(o.code), style: Type.ui(16, weight: 580, color: Palette.ink)),
                          Text(
                            o.simulated ? context.t.tagSimulator : 'Stripe, ${context.t.tagTest}',
                            style: Type.ui(13.5, color: Palette.inkDim),
                          ),
                        ],
                      ),
                    ),
                    Radio<String>(value: o.code, activeColor: Palette.berry),
                    const SizedBox(width: 6),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

/// Plain signs of our own instead of the companies' logos.
class _Mark extends StatelessWidget {
  const _Mark(this.code);
  final String code;

  @override
  Widget build(BuildContext context) {
    final icon = switch (code) {
      'card' => Icons.credit_card,
      'apple_pay' => Icons.apple,
      'google_pay' => Icons.contactless_outlined,
      'sbp' || 'vietqr' => Icons.qr_code_2,
      'klarna' => Icons.schedule,
      _ => Icons.account_balance_outlined,
    };
    return Icon(icon, size: 26, color: Palette.ink);
  }
}
