// Draws the app icon with the app's own flower engine:
//   flutter test tool/render_icon_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stemwick/app/theme.dart';
import 'package:stemwick/features/bouquet/presentation/flower_engine/scene.dart';
import 'package:stemwick/features/bouquet/presentation/flower_engine/scene_painter.dart';
import 'package:stemwick/features/bouquet/presentation/flower_engine/species_painter.dart';

const _side = 1024.0;

void main() {
  final folder = Directory('tool/icon')..createSync(recursive: true);

  Future<void> draw(String name, void Function(Canvas c) paint) async {
    final recorder = ui.PictureRecorder();
    paint(Canvas(recorder));
    final image = await recorder.endRecording().toImage(_side.toInt(), _side.toInt());
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('${folder.path}/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  }

  void ground(Canvas c) => c.drawRect(
    const Offset(0, 0) & const Size.square(_side),
    Paint()
      ..shader = const RadialGradient(
        center: Alignment(-.3, -.35),
        radius: 1.1,
        colors: [Color(0xFF3B5548), Palette.stage],
      ).createShader(const Offset(0, 0) & const Size.square(_side)),
  );

  void head(Canvas c, Species species, Offset at, double diameter, {double turn = 0}) {
    final cache = SpriteCache()..beginPaint();
    // The still has a margin around the petals.
    final extent = diameter * 1.0;
    final image = cache.head(species, defaultVarieties[species]!, 1, SpriteCache.frames - 1, extent)!;
    c
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(turn)
      ..drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        Rect.fromCenter(center: Offset.zero, width: extent, height: extent),
        Paint()..filterQuality = FilterQuality.high,
      )
      ..restore();
  }

  test('icon', () async {
    await draw('ground', ground);
    // Android cuts its icons into different shapes: the flower stays inside the safe two thirds.
    await draw('flower', (c) => head(c, Species.anemone, const Offset(512, 512), 1120));
    await draw('icon', (c) {
      ground(c);
      head(c, Species.anemone, const Offset(512, 516), 1500);
    });
  });
}
