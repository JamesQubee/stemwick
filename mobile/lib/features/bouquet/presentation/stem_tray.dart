import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../shared/texts.dart';
import '../application/bouquet_controller.dart';
import '../domain/bouquet.dart';
import 'bouquet_stage.dart';
import 'flower_thumb.dart';

/// The florist's bench: tap a stem to add it, drag it into the vase, minus to take one out.
class StemTray extends ConsumerWidget {
  const StemTray({super.key, required this.link});
  final StageLink link;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final counts = ref.watch(bouquetProvider.select((b) => b.counts));
    return SizedBox(
      height: 128 * MediaQuery.textScalerOf(context).scale(1).clamp(1, 1.5),
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: StemKind.values.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) => _StemCard(StemKind.values[i], count: counts[StemKind.values[i]] ?? 0, link: link),
      ),
    );
  }
}

class _StemCard extends ConsumerWidget {
  const _StemCard(this.kind, {required this.count, required this.link});
  final StemKind kind;
  final int count;
  final StageLink link;

  void _add(BuildContext context, WidgetRef ref) {
    final box = context.findRenderObject()! as RenderBox;
    if (ref.read(bouquetProvider).isFull) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(context.t.builderFull)));
      return;
    }
    link.from = box.localToGlobal(Offset(box.size.width / 2, 34));
    HapticFeedback.lightImpact();
    ref.read(bouquetProvider.notifier).add(kind);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final price = ref.watch(priceListProvider).value?.priceOf(kind.itemId, ref.watch(regionProvider));
    final priceText = price == null ? '' : context.price(price);
    final name = context.t.stem(kind);
    final card = Material(
      color: Palette.stageRaised,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _add(context, ref),
        child: SizedBox(
          width: 98,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FlowerThumb(kind, size: 58),
              const SizedBox(height: 6),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Type.ui(14, weight: 600, color: Palette.onStage),
              ),
              Text(priceText, style: Type.ui(13, color: Palette.onStageDim, digits: true)),
            ],
          ),
        ),
      ),
    );
    return SizedBox(
      width: 98,
      child: Stack(
        children: [
          Positioned.fill(
            child: Draggable<StemKind>(
              data: kind,
              // The tray scrolls sideways, so a drag starts by pulling the flower up.
              affinity: Axis.vertical,
              dragAnchorStrategy: (_, _, _) => const Offset(48, 48),
              feedback: FlowerThumb(kind, size: 96),
              childWhenDragging: Opacity(opacity: .45, child: card),
              child: Semantics(
                button: true,
                label: context.t.addStem(name, priceText),
                excludeSemantics: true,
                onTap: () => _add(context, ref),
                child: card,
              ),
            ),
          ),
          if (count > 0) ...[
            Positioned(
              left: 8,
              top: 8,
              child: IgnorePointer(
                child: Container(
                  constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                  alignment: Alignment.center,
                  decoration: const ShapeDecoration(color: Palette.onStage, shape: StadiumBorder()),
                  child: Text(
                    '$count',
                    style: Type.ui(13.5, weight: 700, color: Palette.stage, digits: true, height: 1),
                  ),
                ),
              ),
            ),
            Positioned(
              right: -4,
              top: -4,
              child: IconButton(
                tooltip: context.t.removeStem(name),
                onPressed: () => ref.read(bouquetProvider.notifier).removeLast(kind),
                icon: const Icon(Icons.remove_circle, color: Palette.onStageDim, size: 22),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
