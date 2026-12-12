import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stemwick/app/theme.dart';
import 'package:stemwick/features/bouquet/domain/bouquet.dart';
import 'package:stemwick/features/bouquet/presentation/bouquet_stage.dart';
import 'package:stemwick/features/bouquet/presentation/flower_engine/scene.dart';

/// Edges are smoothed a little differently from machine to machine; a changed flower differs by far more.
class _Tolerant extends LocalFileComparator {
  _Tolerant(super.testFile);
  static const _allowed = .01;

  @override
  Future<bool> compare(Uint8List image, Uri golden) async {
    final result = await GoldenFileComparator.compareLists(image, await getGoldenBytes(golden));
    if (result.passed || result.diffPercent <= _allowed) return true;
    throw FlutterError(await generateFailureOutput(result, golden, basedir));
  }
}

void main() {
  setUpAll(() => goldenFileComparator = _Tolerant(File('test/flowers_golden_test.dart').absolute.uri));

  const looks = {
    BouquetMood.calm: ('growing', 0),
    BouquetMood.breathing: ('asking_the_bank', 1500),
    BouquetMood.hurt: ('refused', 700),
    BouquetMood.celebrating: ('paid', 1600),
  };
  for (final MapEntry(key: mood, value: (name, after)) in looks.entries) {
    testWidgets('the bouquet says "$name"', (tester) async {
      tester.view
        ..physicalSize = const Size(390, 480)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final stems = Bouquet.of(Preset.garden.counts).stems;
      Widget stage(BouquetMood mood) => Directionality(
        textDirection: TextDirection.ltr,
        child: DecoratedBox(
          decoration: const BoxDecoration(gradient: stageLight),
          child: BouquetStage(stems: stems, mood: mood, settled: true, wrap: WrapPaper.sage),
        ),
      );
      await tester.pumpWidget(stage(BouquetMood.calm));
      // The stage draws a few flower heads per frame; give it enough frames for all of them.
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pumpWidget(stage(mood));
      for (var t = 0; t < after; t += 16) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await expectLater(find.byType(BouquetStage), matchesGoldenFile('goldens/bouquet_$name.png'));
      await tester.pumpWidget(const SizedBox());
    });
  }
}
