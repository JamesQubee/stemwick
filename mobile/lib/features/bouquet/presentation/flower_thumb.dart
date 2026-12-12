import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../domain/bouquet.dart';
import 'flower_engine/scene.dart';
import 'flower_engine/scene_painter.dart';
import 'flower_engine/species_painter.dart';
import 'flower_looks.dart';

/// One open flower head, for lists and for the finger while dragging.
class FlowerThumb extends StatelessWidget {
  const FlowerThumb(this.kind, {super.key, this.size = 56});

  final StemKind kind;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _ThumbPainter(speciesOf(kind), MediaQuery.devicePixelRatioOf(context)),
  );
}

class _ThumbPainter extends CustomPainter {
  const _ThumbPainter(this.species, this.ratio);
  final Species species;
  final double ratio;

  @override
  void paint(Canvas canvas, Size size) {
    flowerSprites.beginPaint();
    final line = isLine(species);
    // Line flowers are three units tall, open heads two.
    final extent = size.shortestSide / 2 * (line ? 1.16 : 1.7);
    final ui.Image? head = flowerSprites.head(
      species,
      defaultVarieties[species]!,
      1,
      SpriteCache.frames - 1,
      extent * 2 * ratio,
    );
    if (head == null) return;
    canvas.translate(size.width / 2, size.height / 2);
    if (line) canvas.rotate(.5);
    canvas.drawImageRect(
      head,
      Rect.fromLTWH(0, 0, head.width.toDouble(), head.height.toDouble()),
      Rect.fromCenter(center: Offset.zero, width: extent * 2, height: extent * 2),
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(_ThumbPainter old) => old.species != species;
}
