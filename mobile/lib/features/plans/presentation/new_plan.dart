import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/region.dart';
import '../../../shared/pressable.dart';
import '../../../shared/texts.dart';
import '../../bouquet/application/bouquet_controller.dart';
import '../../bouquet/presentation/region_button.dart';
import '../../checkout/application/payment_controller.dart';
import '../../checkout/domain/method.dart';
import '../../checkout/presentation/method_list.dart';
import '../../checkout/presentation/pay_for.dart';
import '../../orders/domain/order.dart';
import '../application/plans_controller.dart';

final _planMethodProvider = NotifierProvider<_PlanMethod, String?>(_PlanMethod.new);

class _PlanMethod extends Notifier<String?> {
  @override
  String? build() => null;
  void choose(String code) => state = code;
}

({List<MethodOffer> offers, String? chosen}) _watchMethods(WidgetRef ref) {
  final region = ref.watch(regionProvider);
  final offers = ref.watch(methodsProvider((region: region, kind: OrderKind.plan))).value ?? const <MethodOffer>[];
  final wanted = ref.watch(_planMethodProvider);
  return (offers: offers, chosen: offers.any((o) => o.code == wanted) ? wanted : offers.firstOrNull?.code);
}

/// Choose a size and a rhythm.
class NewPlan extends ConsumerWidget {
  const NewPlan({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final text = Theme.of(context).textTheme;
    final draft = ref.watch(planProvider);
    final controller = ref.read(planProvider.notifier);
    final prices = ref.watch(priceListProvider).value;
    final region = ref.watch(regionProvider);
    final sold = prices == null || prices.sells(PlanSize.m.itemId, region);
    final methods = _watchMethods(ref);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t.plansTitle, style: text.headlineMedium),
        const SizedBox(height: 6),
        Text(t.plansBody, style: text.bodyLarge!.copyWith(color: Palette.inkDim)),
        const SizedBox(height: 20),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, size) in PlanSize.values.indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: _SizeCard(size: size, selected: size == draft.size, onTap: () => controller.chooseSize(size)),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 22),
        if (!sold)
          Text(t.plansNotHere, style: text.bodyLarge)
        else ...[
          Text(t.howOften, style: text.titleMedium),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (weeks, label) in [(1, t.every1), (2, t.every2), (4, t.every4)])
                ChoicePill(
                  label: label,
                  selected: draft.everyWeeks == weeks,
                  onTap: () => controller.chooseWeeks(weeks),
                ),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(child: Text(t.payTitle, style: text.titleMedium)),
              const RegionButton(),
            ],
          ),
          const SizedBox(height: 10),
          MethodList(
            offers: methods.offers,
            chosen: methods.chosen,
            onChoose: ref.read(_planMethodProvider.notifier).choose,
          ),
        ],
      ],
    );
  }
}

class _SizeCard extends ConsumerWidget {
  const _SizeCard({required this.size, required this.selected, required this.onTap});
  final PlanSize size;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final price = ref.watch(planPriceProvider(size));
    final ink = selected ? Palette.paper : Palette.ink;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? Palette.ink : Palette.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: selected ? Palette.ink : Palette.line, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(13, 13, 8, 13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(switch (size) {
                  PlanSize.s => t.planS,
                  PlanSize.m => t.planM,
                  PlanSize.l => t.planL,
                }, style: Type.ui(15, weight: 600, color: ink)),
                const SizedBox(height: 2),
                Text(
                  t.planStems(size.stems),
                  style: Type.ui(13.5, color: selected ? Palette.onStageDim : Palette.inkDim),
                ),
                const SizedBox(height: 12),
                FittedBox(
                  child: Text(
                    price == null ? '–' : context.price(price),
                    style: Type.ui(17, weight: 650, color: ink, digits: true),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SubscribeButton extends ConsumerStatefulWidget {
  const SubscribeButton({super.key});

  @override
  ConsumerState<SubscribeButton> createState() => _SubscribeButtonState();
}

class _SubscribeButtonState extends ConsumerState<SubscribeButton> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final draft = ref.watch(planProvider);
    final price = ref.watch(planPriceProvider(draft.size));
    final method = _watchMethods(ref).chosen;
    if (price == null && ref.watch(priceListProvider).hasValue) {
      return FilledButton(
        onPressed: () => ref.read(regionProvider.notifier).choose(Region.eu),
        child: Text(t.showInEuro),
      );
    }
    return FilledButton(
      onPressed: _busy || price == null || method == null
          ? null
          : () async {
              setState(() => _busy = true);
              final messenger = ScaffoldMessenger.of(context);
              try {
                final order = await ref.read(planProvider.notifier).subscribe(price);
                if (!context.mounted) return;
                unawaited(payFor(context, ref, order, method));
              } on Exception {
                messenger.showSnackBar(SnackBar(content: Text(t.offlineBody)));
              } finally {
                if (mounted) setState(() => _busy = false);
              }
            },
      child: _busy
          ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
          : Text(t.subscribe(priceOrDash(context, price))),
    );
  }
}
