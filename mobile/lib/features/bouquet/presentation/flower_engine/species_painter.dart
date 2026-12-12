import 'dart:math' as math;
import 'dart:ui';

import 'petal.dart';

enum Species { peony, tulip, anemone, chamomile, lavender, eucalyptus }

/// Colours of one variety. The same species can be sold in several varieties.
class Variety {
  const Variety(this.core, this.body, this.tip, {this.accent = const Color(0xFFF2B632)});

  final Color core;
  final Color body;
  final Color tip;
  final Color accent;
}

const defaultVarieties = <Species, Variety>{
  Species.peony: Variety(Color(0xFFB5123F), Color(0xFFEE5C86), Color(0xFFFFC2CF)),
  Species.tulip: Variety(Color(0xFFB3260A), Color(0xFFF2622B), Color(0xFFFFB25A)),
  Species.anemone: Variety(Color(0xFFF7F1FF), Color(0xFF8A63E8), Color(0xFFB79BFF), accent: Color(0xFF191433)),
  Species.chamomile: Variety(Color(0xFFDDE3D2), Color(0xFFFDFCF4), Color(0xFFFFFFFF)),
  Species.lavender: Variety(Color(0xFF4A35A0), Color(0xFF7C66DB), Color(0xFFB7A6FF)),
  Species.eucalyptus: Variety(Color(0xFF3E6656), Color(0xFF7FA893), Color(0xFFC3DCCB)),
};

const _green = Color(0xFF4F8A4B);
const _greenDeep = Color(0xFF24502F);
const _greenTip = Color(0xFF8DBE6A);

/// Slow start, long soft landing: how a flower opens in a time-lapse.
double _ease(double t) {
  final c = t.clamp(0.0, 1.0);
  final s = c * c * (3 - 2 * c);
  return s + (1 - math.pow(1 - c, 2.2).toDouble() - s) * .35;
}

double _noise(int seed, int i) {
  final v = math.sin(seed * 127.1 + i * 311.7) * 43758.5453;
  return v - v.floorToDouble();
}

/// How wide a head is at [bloom], as a share of the open one. Two stills of one flower fade into each
/// other without a ghost around them only when both are drawn at the same width.
double headSpread(Species species, double bloom) => switch (species) {
  Species.peony => lerp(.5, 1, _ease(bloom * 1.42)),
  Species.anemone => lerp(.46, 1, _ease(bloom * 1.35)),
  Species.chamomile => lerp(.4, 1, _ease(bloom * 1.3)),
  _ => 1,
};

/// Draws a flower head in unit space: the centre is the origin, an open head has a radius of about 1,
/// and the stem leaves downwards. [bloom] runs from 0 (bud) to 1 (fully open).
void paintHead(Canvas canvas, Species species, Variety v, double bloom, {int seed = 1}) {
  switch (species) {
    case Species.peony:
      _peony(canvas, v, bloom, seed);
    case Species.tulip:
      _tulip(canvas, v, bloom, seed);
    case Species.anemone:
      _anemone(canvas, v, bloom, seed);
    case Species.chamomile:
      _chamomile(canvas, v, bloom, seed);
    case Species.lavender:
      _lavender(canvas, v, bloom, seed);
    case Species.eucalyptus:
      _eucalyptus(canvas, v, bloom, seed);
  }
}

/// One ring of petals around the centre. Petals at the back are drawn first so the front ones overlap.
void _ring(
  Canvas canvas, {
  required int count,
  required PetalShape shape,
  required PetalPaint paint,
  required int seed,
  double turn = 0,
  double jitter = .12,
  double squash = 1,
  Offset centre = Offset.zero,
}) {
  final order = List.generate(count, (i) => i);
  double angleOf(int i) => turn + i * math.pi * 2 / count + (_noise(seed, i) - .5) * jitter * 2;
  order.sort((a, b) => math.cos(angleOf(b)).compareTo(math.cos(angleOf(a))));
  for (final i in order) {
    final a = angleOf(i);
    final size = 1 + (_noise(seed, i + 40) - .5) * .16;
    // The light comes from the upper left.
    final light = math.cos(a + .7);
    canvas.save();
    canvas.translate(centre.dx, centre.dy);
    canvas.scale(1, squash);
    canvas.rotate(a);
    paintPetal(canvas, shape.scaled(size, 1), paint, seed: seed * 31 + i, light: light);
    canvas.restore();
  }
}

void _sepals(Canvas canvas, double size, int seed) {
  _ring(
    canvas,
    count: 5,
    shape: PetalShape(length: size, width: size * .42, belly: .4, roundness: .9),
    paint: const PetalPaint(core: _greenDeep, body: _green, tip: _greenTip, veins: 1, shadow: 0, rim: .15),
    seed: seed,
    turn: .4,
  );
}

void _peony(Canvas canvas, Variety v, double bloom, int seed) {
  _sepals(canvas, lerp(.56, .74, _ease(bloom)), seed);
  // length, width, count, ruffle, inward shift towards the back of the bowl
  const layers = [
    (1.02, .98, 8, .05, .0),
    (.9, .88, 8, .06, .03),
    (.77, .76, 8, .07, .06),
    (.63, .64, 8, .08, .09),
    (.5, .54, 7, .09, .11),
    (.37, .44, 7, .1, .13),
    (.25, .32, 6, .1, .14),
  ];
  for (var i = 0; i < layers.length; i++) {
    final (len, wid, count, ruffle, shift) = layers[i];
    final open = _ease(bloom * 1.42 - i * .07);
    final depth = i / (layers.length - 1);
    // A bud is a tight ball: every ring starts at nearly the same small radius.
    final l = lerp(.5 - depth * .3, len, open);
    final w = lerp(.62 - depth * .28, wid, open);
    _ring(
      canvas,
      count: count,
      shape: PetalShape(length: l, width: w, belly: .7, roundness: .46, ruffle: ruffle * open, notch: .05 * open),
      paint: PetalPaint(
        core: shade(v.core, -.04 + depth * .02),
        body: Color.lerp(v.body, v.core, depth * .35)!,
        tip: Color.lerp(v.tip, v.body, depth * .38)!,
        veins: i < 4 ? 5 : 0,
        rim: .3,
        shadow: .36,
        coreStop: .12,
        bodyStop: .55,
      ),
      seed: seed * 17 + i,
      turn: i * .41 + seed * .3,
      squash: lerp(.92, .86, open),
      centre: Offset(0, -shift * open),
    );
  }
  _budCalyx(canvas, bloom, .5, seed);
}

/// Green sepals that still hold the bud from the front; they drop back as the flower opens.
void _budCalyx(Canvas canvas, double bloom, double size, int seed) {
  final gone = _ease(bloom * 2.4);
  if (gone >= 1) return;
  for (final a in const [-.62, .62, 0.0]) {
    canvas.save();
    canvas.translate(0, size * lerp(1.02, 1.3, gone));
    canvas.rotate(a * lerp(.8, 1.9, gone));
    paintPetal(
      canvas,
      PetalShape(length: size * lerp(1.25, .5, gone), width: size * lerp(.78, .4, gone), belly: .42, roundness: .8),
      const PetalPaint(core: _greenDeep, body: _green, tip: _greenTip, veins: 3, shadow: .25, rim: .3),
      seed: seed,
      light: -a,
    );
    canvas.restore();
  }
}

void _anemone(Canvas canvas, Variety v, double bloom, int seed) {
  _sepals(canvas, lerp(.42, .5, bloom), seed);
  for (var i = 0; i < 2; i++) {
    final open = _ease(bloom * 1.35 - i * .12);
    _ring(
      canvas,
      count: i == 0 ? 7 : 6,
      shape: PetalShape(
        length: (i == 0 ? 1.0 : .88) * lerp(.46, 1, open),
        width: (i == 0 ? .82 : .74) * lerp(.7, 1, open),
        belly: .66,
        roundness: .5,
        ruffle: .025 * open,
        notch: .03,
      ),
      paint: PetalPaint(
        core: v.core,
        body: v.body,
        tip: v.tip,
        veins: 7,
        veinAlpha: .22,
        coreStop: .2,
        bodyStop: .52,
        rim: .4,
      ),
      seed: seed * 13 + i,
      turn: i * .5 + seed * .2,
      squash: .9,
    );
  }
  _budCalyx(canvas, bloom, .42, seed);
  final c = _ease(bloom * 1.6 - .5);
  if (c <= 0) return;
  canvas.save();
  canvas.scale(c, c * .92);
  // Stamens: a loose dark ring around a velvety button.
  final ink = Paint()..color = v.accent;
  final thread = Paint()
    ..color = v.accent.withValues(alpha: .7)
    ..style = PaintingStyle.stroke
    ..strokeWidth = .009;
  for (var i = 0; i < 46; i++) {
    final a = i * 2.39996 + seed;
    final r = .24 + _noise(seed, i) * .13;
    final p = Offset(math.cos(a) * r, math.sin(a) * r);
    canvas.drawLine(p * .55, p, thread);
    canvas.drawCircle(p, .017 + _noise(seed, i + 9) * .01, ink);
  }
  canvas.drawCircle(
    Offset.zero,
    .165,
    Paint()
      ..shader = Gradient.radial(
        const Offset(-.05, -.06),
        .2,
        [shade(v.accent, .2, saturate: -.1), v.accent, shade(v.accent, -.05)],
        const [0, .55, 1],
      ),
  );
  for (var i = 0; i < 26; i++) {
    final a = i * 2.39996, r = .03 * math.sqrt(i.toDouble());
    canvas.drawCircle(Offset(math.cos(a) * r, math.sin(a) * r), .009, Paint()..color = const Color(0x44FFFFFF));
  }
  canvas.restore();
}

void _chamomile(Canvas canvas, Variety v, double bloom, int seed) {
  _sepals(canvas, .34, seed);
  for (var i = 0; i < 2; i++) {
    final open = _ease(bloom * 1.3 - i * .1);
    _ring(
      canvas,
      count: 13,
      shape: PetalShape(
        length: (i == 0 ? 1.0 : .93) * lerp(.4, 1, open),
        width: .25 * lerp(.8, 1, open),
        belly: .66,
        roundness: .42,
        notch: .04,
      ),
      paint: PetalPaint(
        core: v.core,
        body: v.body,
        tip: v.tip,
        vein: const Color(0xFF9AA58C),
        veins: 3,
        veinAlpha: .3,
        shadow: .2,
        rim: .2,
        coreStop: .2,
        bodyStop: .5,
      ),
      seed: seed * 11 + i,
      turn: i * .24,
      jitter: .05,
      squash: .9,
    );
  }
  const r = .31;
  canvas.drawCircle(
    const Offset(0, .02),
    r * 1.16,
    Paint()
      ..shader = Gradient.radial(
        const Offset(0, .02),
        r * 1.16,
        const [Color(0x77301800), Color(0x77301800), Color(0x00301800)],
        const [0, .8, 1],
      ),
  );
  canvas.drawCircle(
    Offset.zero,
    r,
    Paint()
      ..shader = Gradient.radial(
        const Offset(-.08, -.1),
        r * 1.25,
        [shade(v.accent, .14), v.accent, shade(v.accent, -.2, saturate: .1, hue: -.02)],
        const [0, .5, 1],
      ),
  );
  for (var i = 0; i < 90; i++) {
    final a = i * 2.39996, d = r * .96 * math.sqrt(i / 90);
    final p = Offset(math.cos(a) * d, math.sin(a) * d);
    canvas.drawCircle(p, .017, Paint()..color = shade(v.accent, -.16).withValues(alpha: .55));
    canvas.drawCircle(p.translate(-.004, -.006), .011, Paint()..color = shade(v.accent, .16));
  }
}

/// Tulips are seen from the side: three petals behind, three in front.
void _tulip(Canvas canvas, Variety v, double bloom, int seed) {
  final open = _ease(bloom);
  final paintBack = PetalPaint(
    core: shade(v.core, -.06),
    body: shade(v.body, -.1),
    tip: shade(v.tip, -.08),
    veins: 5,
    shadow: 0,
    rim: .2,
    coreStop: .1,
    bodyStop: .6,
  );
  final paintFront = PetalPaint(
    core: shade(v.core, .02),
    body: v.body,
    tip: v.tip,
    veins: 7,
    veinAlpha: .2,
    shadow: .3,
    rim: .45,
    coreStop: .05,
    bodyStop: .55,
  );
  final h = lerp(1.5, 1.78, open);
  void petal(double angle, double dx, double width, PetalPaint p, {double bend = 0, double len = 1, int s = 0}) {
    canvas.save();
    canvas.translate(dx, .8);
    canvas.rotate(angle);
    paintPetal(
      canvas,
      PetalShape(length: h * len, width: width, belly: .52, roundness: .62, bend: bend, ruffle: .012),
      p,
      seed: seed * 5 + s,
      light: -math.sin(angle) * 1.4,
    );
    canvas.restore();
  }

  petal(-.05 - .12 * open, -.07, .74, paintBack, len: 1.0, s: 1);
  petal(.07 + .14 * open, .07, .74, paintBack, len: 1.02, s: 2);
  petal(0, 0, .74, paintBack, len: 1.04, s: 3);
  petal(-lerp(.06, .3, open), -.09, .72, paintFront, bend: -.02 - .1 * open, len: .97, s: 4);
  petal(lerp(.06, .32, open), .09, .72, paintFront, bend: .02 + .1 * open, len: .96, s: 5);
  petal(.015, 0, .86, paintFront, len: .9, s: 6);
}

void _lavender(Canvas canvas, Variety v, double bloom, int seed) {
  const whorls = 11;
  canvas.drawLine(
    const Offset(0, 1.5),
    const Offset(0, -1.35),
    Paint()
      ..color = _green
      ..strokeWidth = .05
      ..strokeCap = StrokeCap.round,
  );
  for (var i = 0; i < whorls; i++) {
    final f = i / (whorls - 1);
    final y = lerp(1.15, -1.45, math.pow(f, .92).toDouble());
    final grow = _ease(bloom * 2.1 - f * 1.1);
    final size = lerp(.33, .19, f) * lerp(.45, 1, grow) * (.88 + _noise(seed, i) * .3);
    const n = 5;
    for (var row = 0; row < 2; row++) {
      for (var j = 0; j < n; j++) {
        final spread = (j / (n - 1) - .5) * 2;
        final a = spread * lerp(1.35, 1.0, f) + (_noise(seed + i, j + row * 7) - .5) * .55;
        canvas.save();
        canvas.translate(spread * .05 + (_noise(seed, i + 20) - .5) * .05, y + row * .05);
        canvas.rotate(a);
        paintPetal(
          canvas,
          PetalShape(length: size * (row == 0 ? 1 : .78), width: size * .56, belly: .68, roundness: .5),
          PetalPaint(
            core: v.core,
            body: Color.lerp(v.core, v.body, lerp(.45, 1, grow))!,
            tip: Color.lerp(v.body, v.tip, grow)!,
            veins: 0,
            shadow: .22,
            rim: .3,
          ),
          seed: seed * 3 + i * 10 + j,
          light: -spread,
        );
        canvas.restore();
      }
    }
  }
}

void _eucalyptus(Canvas canvas, Variety v, double bloom, int seed) {
  const pairs = 7;
  Offset at(double f) => Offset(math.sin(f * 2.2 + seed) * .12 * f, lerp(1.5, -1.5, f));
  final twig = Path()..moveTo(at(0).dx, at(0).dy);
  for (var i = 1; i <= 12; i++) {
    twig.lineTo(at(i / 12).dx, at(i / 12).dy);
  }
  canvas.drawPath(
    twig,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .045
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF6E6A4E),
  );
  final p = PetalPaint(core: v.core, body: v.body, tip: v.tip, veins: 3, veinAlpha: .25, shadow: .24, rim: .35);
  for (var i = 0; i < pairs; i++) {
    final f = i / (pairs - 1);
    final grow = _ease(bloom * 1.9 - f * .9);
    if (grow <= 0) continue;
    final size = lerp(.66, .36, f) * lerp(.3, 1, grow);
    final o = at(.08 + f * .88);
    for (final side in const [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(o.dx, o.dy);
      canvas.rotate(side * lerp(.5, 1.12, grow) * lerp(1, .72, f) + (_noise(seed, i * 2 + side.toInt()) - .5) * .4);
      paintPetal(
        canvas,
        PetalShape(length: size, width: size * .86, belly: .56, roundness: .55),
        p,
        seed: seed + i,
        light: -side * .8,
      );
      canvas.restore();
    }
  }
  canvas.save();
  canvas.translate(at(1).dx, at(1).dy);
  paintPetal(canvas, const PetalShape(length: .3, width: .24, belly: .5), p, seed: seed, light: .4);
  canvas.restore();
}
