import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:stemwick/features/bouquet/presentation/flower_engine/species_painter.dart';

void main() {
  test('species sheet', () async {
    const cell = 260.0;
    const stages = [0.0, .25, .5, .75, 1.0];
    final w = cell * stages.length, h = cell * Species.values.length;
    final rec = PictureRecorder();
    final c = Canvas(rec);
    c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFF121A17));
    for (final s in Species.values) {
      for (var i = 0; i < stages.length; i++) {
        c.save();
        c.translate(cell * (i + .5), cell * (s.index + .5));
        final tall = s == Species.lavender || s == Species.eucalyptus || s == Species.tulip;
        c.scale(tall ? 78 : 118);
        paintHead(c, s, defaultVarieties[s]!, stages[i], seed: 3);
        c.restore();
      }
    }
    final img = await rec.endRecording().toImage(w.toInt(), h.toInt());
    final png = await img.toByteData(format: ImageByteFormat.png);
    File('../../spike/out/species.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}
