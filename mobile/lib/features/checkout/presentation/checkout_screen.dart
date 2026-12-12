import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../shared/pressable.dart';
import '../../../shared/rolling_text.dart';
import '../../../shared/sheet_page.dart';
import '../../../shared/texts.dart';
import '../../../shared/trouble.dart';
import '../../bouquet/application/bouquet_controller.dart';
import '../../bouquet/domain/bouquet.dart';
import '../../bouquet/presentation/bouquet_stage.dart';
import '../../bouquet/presentation/flower_engine/scene.dart';
import '../../bouquet/presentation/flower_looks.dart';
import '../../bouquet/presentation/region_button.dart';
import '../../orders/domain/order.dart';
import '../../orders/presentation/receipt.dart';
import '../application/checkout_controller.dart';
import '../application/payment_controller.dart';
import '../domain/delivery.dart';
import 'method_list.dart';
import 'pay_for.dart';

class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  late final _note = TextEditingController(text: ref.read(checkoutProvider).note);
  bool _placing = false;
  bool _wrapped = false;
  Timer? _unwrap;

  @override
  void dispose() {
    _unwrap?.cancel();
    _note.dispose();
    super.dispose();
  }

  /// Shows the chosen paper on the bouquet for a moment.
  void _tryOn({WrapPaper? wrap, Ribbon? ribbon}) {
    ref.read(bouquetProvider.notifier).dress(wrap: wrap, ribbon: ribbon);
    setState(() => _wrapped = true);
    _unwrap?.cancel();
    _unwrap = Timer(const Duration(seconds: 4), () => mounted ? setState(() => _wrapped = false) : null);
  }

  void _say(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _pay(String method) async {
    setState(() => _placing = true);
    final t = context.t;
    try {
      final placed = await ref.read(checkoutProvider.notifier).placeOrder();
      if (!mounted) return;
      switch (placed) {
        case Ordered(:final order):
          unawaited(payFor(context, ref, order, method, replace: true));
        case PriceChanged(:final price):
          _say(t.priceChanged(context.price(price)));
        case SlotGone():
          _say(t.slotGone);
      }
    } on Exception {
      if (mounted) _say(t.offlineBody);
    } finally {
      if (mounted) setState(() => _placing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final text = Theme.of(context).textTheme;
    final bouquet = ref.watch(bouquetProvider);
    final region = ref.watch(regionProvider);
    final prices = ref.watch(priceListProvider).value;
    final total = ref.watch(bouquetTotalProvider);
    final draft = ref.watch(checkoutProvider);
    final methods = ref.watch(methodsProvider((region: region, kind: OrderKind.shop)));
    final offers = methods.value ?? const [];
    final method = offers.any((o) => o.code == draft.method) ? draft.method : offers.firstOrNull?.code;

    return SheetPage(
      title: t.checkoutTitle,
      stageShare: .34,
      stage: BouquetStage(
        stems: bouquet.stems,
        settled: true,
        mood: _wrapped ? BouquetMood.wrapped : BouquetMood.calm,
        wrap: bouquet.wrap,
        ribbon: bouquet.ribbon,
      ),
      footer: FilledButton(
        onPressed: _placing || method == null || total == null ? null : () => _pay(method),
        child: _placing
            ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: FittedBox(
                      child: RollingText(
                        t.payAmount(priceOrDash(context, total)),
                        style: Type.ui(17, weight: 620, color: Colors.white, digits: true),
                      ),
                    ),
                  ),
                ],
              ),
      ),
      children: [
        if (prices != null) Receipt(lines: prices.linesFor(bouquet, region), total: total!),
        const SizedBox(height: 26),
        Text(t.paperTitle, style: text.titleMedium),
        const SizedBox(height: 10),
        _Swatches(
          colors: {for (final p in WrapPaper.values) p: paperColors[p]!.$1},
          chosen: bouquet.wrap,
          nameOf: t.paper,
          onChoose: (p) => _tryOn(wrap: p),
        ),
        const SizedBox(height: 18),
        Text(t.ribbonTitle, style: text.titleMedium),
        const SizedBox(height: 10),
        _Swatches(
          colors: ribbonColors,
          chosen: bouquet.ribbon,
          nameOf: t.ribbon,
          onChoose: (r) => _tryOn(ribbon: r),
        ),
        const SizedBox(height: 26),
        Text(t.noteTitle, style: text.titleMedium),
        const SizedBox(height: 10),
        TextField(
          controller: _note,
          maxLength: 140,
          maxLines: 2,
          minLines: 1,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(hintText: t.noteHint, counterText: ''),
          onChanged: ref.read(checkoutProvider.notifier).write,
        ),
        const SizedBox(height: 26),
        Text(t.whenTitle, style: text.titleMedium),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final slot in deliverySlots(DateTime.now()))
              ChoicePill(
                label: slotLabel(context, slot),
                selected: slot == draft.slot,
                onTap: () => ref.read(checkoutProvider.notifier).chooseSlot(slot),
              ),
          ],
        ),
        const SizedBox(height: 26),
        Row(
          children: [
            Expanded(child: Text(t.payTitle, style: text.titleMedium)),
            const RegionButton(),
          ],
        ),
        const SizedBox(height: 10),
        methods.when(
          skipLoadingOnReload: true,
          data: (_) =>
              MethodList(offers: offers, chosen: method, onChoose: ref.read(checkoutProvider.notifier).chooseMethod),
          error: (_, _) => Trouble(onRetry: () => ref.invalidate(methodsProvider)),
          loading: () => const SizedBox(height: 120, child: Center(child: CircularProgressIndicator())),
        ),
        const SizedBox(height: 14),
        Text(t.aboutDemo, style: text.bodySmall),
      ],
    );
  }
}

class _Swatches<T> extends StatelessWidget {
  const _Swatches({required this.colors, required this.chosen, required this.nameOf, required this.onChoose});
  final Map<T, Color> colors;
  final T chosen;
  final String Function(T) nameOf;
  final ValueChanged<T> onChoose;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 10,
    runSpacing: 10,
    children: [
      for (final MapEntry(key: value, value: color) in colors.entries)
        Semantics(
          button: true,
          selected: value == chosen,
          label: nameOf(value),
          excludeSemantics: true,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => onChoose(value),
            child: Container(
              width: 48,
              height: 48,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: value == chosen ? Palette.ink : Colors.transparent, width: 2.5),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0x2615211A)),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}
