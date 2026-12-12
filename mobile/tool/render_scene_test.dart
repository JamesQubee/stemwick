import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stemwick/features/bouquet/presentation/flower_engine/scene.dart';
import 'package:stemwick/features/bouquet/presentation/flower_engine/scene_painter.dart';
import 'package:stemwick/features/bouquet/presentation/flower_engine/species_painter.dart';

List<StemSpec> mix(String code) {
  const map = {
    'p': Species.peony,
    't': Species.tulip,
    'a': Species.anemone,
    'c': Species.chamomile,
    'l': Species.lavender,
    'e': Species.eucalyptus,
  };
  return [
    for (var i = 0; i < code.length; i++)
      StemSpec(id: i, species: map[code[i]]!, variety: defaultVarieties[map[code[i]]]!, seed: i * 3 + 1),
  ];
}

void main() {
  test('scenes', () async {
    const size = Size(390, 520);
    const dpr = 2.0;
    final cache = SpriteCache();
    final rec = ui.PictureRecorder();
    final c = Canvas(rec)..scale(dpr);
    var col = 0;
    Future<void> cell(String code, {BouquetMood mood = BouquetMood.calm, double run = 6, double then = 0}) async {
      final s = BouquetScene()..sync(mix(code));
      for (var t = 0.0; t < run; t += 1 / 60) {
        s.tick(1 / 60);
      }
      s.setMood(mood);
      for (var t = 0.0; t < then; t += 1 / 60) {
        s.tick(1 / 60);
      }
      c.save();
      c.translate(size.width * (col % 4), size.height * (col ~/ 4));
      c.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = ui.Gradient.radial(
            const Offset(150, 190),
            420,
            const [Color(0xFF2A3A33), Color(0xFF131C18), Color(0xFF0B110E)],
            const [0, .6, 1],
          ),
      );
      c.clipRect(Offset.zero & size);
      // Let the cache make every still it needs; the last pass is the one that stays.
      for (var i = 0; i < 40; i++) {
        BouquetPainter(s, cache).paint(Canvas(ui.PictureRecorder()), size);
      }
      BouquetPainter(s, cache).paint(c, size);
      c.restore();
      col++;
    }

    await cell('p');
    await cell('paet');
    await cell('ppaatteelcc');
    await cell('pppaaatteeellcccc');
    await cell('ppaatteelcc', mood: BouquetMood.breathing, then: .8);
    await cell('ppaatteelcc', mood: BouquetMood.celebrating, then: .45);
    await cell('ppaatteelcc', mood: BouquetMood.celebrating, then: 2.2);
    await cell('tttttttttee', run: 1.0);
    final img = await rec.endRecording().toImage((size.width * 4 * dpr).toInt(), (size.height * 2 * dpr).toInt());
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File('../../spike/out/scenes.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}
