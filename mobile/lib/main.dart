import 'dart:ui' show FramePhase;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'features/bouquet/presentation/flower_engine/scene.dart';
import 'features/bouquet/presentation/flower_engine/scene_painter.dart';
import 'features/bouquet/presentation/flower_engine/species_painter.dart';

// M0 spike: adds a stem every 0.7 s up to 20, then logs frame times.
void main() => runApp(const MaterialApp(debugShowCheckedModeBanner: false, home: Spike()));

class Spike extends StatefulWidget {
  const Spike({super.key});
  @override
  State<Spike> createState() => _SpikeState();
}

class _SpikeState extends State<Spike> with SingleTickerProviderStateMixin {
  final scene = BouquetScene();
  final cache = SpriteCache();
  late final Ticker ticker;
  Duration last = Duration.zero;
  double acc = 0;
  int n = 0;
  final specs = <StemSpec>[];
  final ui = <double>[], raster = <double>[], gap = <int>[];
  int prev = 0;
  String report = '';

  @override
  void initState() {
    super.initState();
    ticker = createTicker((now) {
      final dt = (now - last).inMicroseconds / 1e6;
      last = now;
      acc += dt;
      if (acc > .7) {
        acc = 0;
        n++;
        if (n <= 20) {
          const order = [Species.peony, Species.eucalyptus, Species.anemone, Species.tulip, Species.chamomile, Species.lavender];
          final s = order[n % 6];
          specs.add(StemSpec(id: n, species: s, variety: defaultVarieties[s]!, seed: n * 3 + 1));
          scene.sync(List.of(specs));
        }
        if (n == 26) scene.setMood(BouquetMood.breathing);
        if (n == 32) scene.setMood(BouquetMood.celebrating);
        if (n == 13 || n == 20 || n == 26 || n == 32 || n == 38) flush('n=$n stems=${specs.length} ${scene.mood.name}');
      }
      scene.tick(dt);
    })..start();
    SchedulerBinding.instance.addTimingsCallback((t) {
      for (final f in t) {
        ui.add(f.buildDuration.inMicroseconds / 1000);
        raster.add(f.rasterDuration.inMicroseconds / 1000);
        final v = f.timestampInMicroseconds(FramePhase.vsyncStart);
        if (prev != 0) gap.add(v - prev);
        prev = v;
      }
    });
  }

  void flush(String tag) {
    String p(List<double> l) {
      final s = [...l]..sort();
      return s.isEmpty ? '-' : '${s[s.length ~/ 2].toStringAsFixed(1)}/${s[(s.length * .95).floor()].toStringAsFixed(1)}/${s.last.toStringAsFixed(1)}';
    }
    final fps = gap.isEmpty ? 0 : 1e6 * gap.length / gap.reduce((a, b) => a + b);
    // ignore: avoid_print
    print('STEMFPS $tag fps=${fps.toStringAsFixed(1)} build(p50/p95/max)=${p(ui)} raster=${p(raster)}');
    ui.clear();
    raster.clear();
    gap.clear();
  }

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: RadialGradient(center: Alignment(-.2, -.3), radius: 1.1, colors: [Color(0xFF2A3A33), Color(0xFF131C18), Color(0xFF0B110E)], stops: [0, .6, 1]),
    ),
    child: CustomPaint(painter: BouquetPainter(scene, cache, pixelRatio: MediaQuery.devicePixelRatioOf(context)), size: Size.infinite),
  );
}
