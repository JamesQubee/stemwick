import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../app/top_bar.dart';
import '../../../shared/pressable.dart';
import '../../../shared/rolling_text.dart';
import '../../../shared/texts.dart';
import '../../../shared/trouble.dart';
import '../application/bouquet_controller.dart';
import '../domain/bouquet.dart';
import 'bouquet_stage.dart';
import 'region_button.dart';
import 'stem_tray.dart';

/// The first thing a customer sees is the product: a vase they can fill.
class BuilderScreen extends ConsumerStatefulWidget {
  const BuilderScreen({super.key});

  @override
  ConsumerState<BuilderScreen> createState() => _BuilderScreenState();
}

class _BuilderScreenState extends ConsumerState<BuilderScreen> {
  final _link = StageLink();

  @override
  Widget build(BuildContext context) {
    final bouquet = ref.watch(bouquetProvider);
    final controller = ref.read(bouquetProvider.notifier);
    final prices = ref.watch(priceListProvider);
    return OnStage(
      child: DecoratedBox(
        decoration: const BoxDecoration(gradient: stageLight),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              const TopBar(trailing: RegionButton()),
              Expanded(
                child: BouquetStage(
                  stems: bouquet.stems,
                  wrap: bouquet.wrap,
                  ribbon: bouquet.ribbon,
                  mouthY: .72,
                  link: _link,
                  onDrop: controller.add,
                  onTakeOut: controller.removeStem,
                  semanticLabel: [
                    context.t.stemCount(bouquet.stems.length),
                    for (final MapEntry(:key, :value) in bouquet.counts.entries) '${context.t.stem(key)}: $value',
                  ].join(', '),
                ),
              ),
              if (prices.hasError && !prices.isLoading)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Trouble(onRetry: () => ref.invalidate(priceListProvider)),
                )
              else ...[
                SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      for (final p in Preset.values)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoicePill(
                            label: context.t.preset(p),
                            selected: false,
                            onTap: () => controller.use(p),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                StemTray(link: _link),
                const _Footer(),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Footer extends ConsumerWidget {
  const _Footer();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final total = ref.watch(bouquetTotalProvider);
    final empty = ref.watch(bouquetProvider.select((b) => b.isEmpty));
    final count = ref.watch(bouquetProvider.select((b) => b.stems.length));
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 16, 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  child: RollingText(
                    priceOrDash(context, empty ? null : total),
                    style: Type.ui(26, weight: 650, color: Palette.onStage, digits: true, height: 1.2),
                  ),
                ),
                Text(
                  empty ? context.t.builderHint : '${context.t.stemCount(count)}, ${context.t.withDelivery}',
                  style: Type.ui(13.5, color: Palette.onStageDim),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Palette.berry, foregroundColor: Colors.white),
            onPressed: empty || total == null ? null : () => context.push('/checkout'),
            child: Text(context.t.toCheckout),
          ),
        ],
      ),
    );
  }
}
