import 'dart:math' as math;
import 'dart:ui';

/// Shape of one petal or leaf in unit space: the base sits at the origin and the tip points up (-y).
class PetalShape {
  const PetalShape({
    required this.length,
    required this.width,
    this.belly = .62,
    this.roundness = .6,
    this.ruffle = 0,
    this.notch = 0,
    this.bend = 0,
  });

  final double length;
  final double width;

  /// Where along the length the petal is widest (0 = base, 1 = tip).
  final double belly;

  /// Lower is rounder at the tip, 1 is pointed.
  final double roundness;

  /// Waviness of the free edge, as a share of the width.
  final double ruffle;

  /// How far the middle of the tip falls back (heart-shaped petals).
  final double notch;

  /// Sideways curve of the mid-line, as a share of the length.
  final double bend;

  PetalShape scaled(double l, double w) => PetalShape(
    length: length * l,
    width: width * w,
    belly: belly,
    roundness: roundness,
    ruffle: ruffle,
    notch: notch,
    bend: bend,
  );
}

double smooth(double a, double b, double x) {
  final t = ((x - a) / (b - a)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

double lerp(double a, double b, double t) => a + (b - a) * t;

/// Colour helpers that work in HSL so that shadows stay rich instead of turning grey.
Color shade(Color c, double amount, {double saturate = 0, double hue = 0}) {
  final r = c.r, g = c.g, b = c.b;
  final mx = math.max(r, math.max(g, b)), mn = math.min(r, math.min(g, b));
  var h = 0.0;
  var l = (mx + mn) / 2;
  var s = 0.0;
  final d = mx - mn;
  if (d > 1e-6) {
    s = l > .5 ? d / (2 - mx - mn) : d / (mx + mn);
    if (mx == r) {
      h = (g - b) / d + (g < b ? 6 : 0);
    } else if (mx == g) {
      h = (b - r) / d + 2;
    } else {
      h = (r - g) / d + 4;
    }
    h /= 6;
  }
  h = (h + hue) % 1;
  l = (l + amount).clamp(0.0, 1.0);
  s = (s + saturate).clamp(0.0, 1.0);
  double channel(double p, double q, double t) {
    if (t < 0) t += 1;
    if (t > 1) t -= 1;
    if (t < 1 / 6) return p + (q - p) * 6 * t;
    if (t < 1 / 2) return q;
    if (t < 2 / 3) return p + (q - p) * (2 / 3 - t) * 6;
    return p;
  }

  if (s == 0) return Color.from(alpha: c.a, red: l, green: l, blue: l);
  final q = l < .5 ? l * (1 + s) : l + s - l * s;
  final p = 2 * l - q;
  return Color.from(
    alpha: c.a,
    red: channel(p, q, h + 1 / 3),
    green: channel(p, q, h),
    blue: channel(p, q, h - 1 / 3),
  );
}

/// Builds a smooth outline by sampling the width profile on both sides and joining the samples with
/// Catmull-Rom splines. The same [seed] always gives the same ruffles.
Path petalPath(PetalShape p, {int seed = 1}) {
  const n = 11;
  final k = math.log(.5) / math.log(p.belly.clamp(.2, .9));
  final rnd = math.Random(seed * 7919 + 13);
  final phaseL = rnd.nextDouble() * 6.28, phaseR = rnd.nextDouble() * 6.28;
  final freq = 2.2 + rnd.nextDouble() * 1.4;

  double half(double s) => p.width / 2 * math.pow(math.sin(math.pi * math.pow(s, k)).clamp(0.0, 1.0), p.roundness);
  double mid(double s) => p.bend * p.length * s * s;
  double yAt(double s) => -p.length * (s - p.notch * smooth(.72, 1, s));
  double wave(double s, double phase) =>
      p.ruffle * p.width * smooth(.35, .9, s) * math.sin(phase + s * freq * math.pi * 2);

  final pts = <Offset>[const Offset(0, 0)];
  for (var i = 1; i < n; i++) {
    final s = math.pow(i / n, .82).toDouble();
    pts.add(Offset(mid(s) - half(s) - wave(s, phaseL), yAt(s) + wave(s, phaseL + 1.3) * .5));
  }
  pts.add(Offset(mid(1), yAt(1)));
  for (var i = n - 1; i >= 1; i--) {
    final s = math.pow(i / n, .82).toDouble();
    pts.add(Offset(mid(s) + half(s) + wave(s, phaseR), yAt(s) + wave(s, phaseR + .7) * .5));
  }
  return smoothClosed(pts);
}

Path smoothClosed(List<Offset> pts, {double tension = .5}) {
  final n = pts.length;
  final path = Path()..moveTo(pts[0].dx, pts[0].dy);
  for (var i = 0; i < n; i++) {
    final p0 = pts[(i - 1 + n) % n], p1 = pts[i], p2 = pts[(i + 1) % n], p3 = pts[(i + 2) % n];
    // Keep the base a point: no tangent through the origin.
    final t1 = i == 0 ? (p2 - p1) * .3 : (p2 - p0) * tension / 3 * 1.0;
    final t2 = (i + 1) % n == 0 ? (p2 - p1) * .3 : (p3 - p1) * tension / 3 * 1.0;
    final c1 = p1 + t1, c2 = p2 - t2;
    path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
  }
  return path..close();
}

class PetalPaint {
  const PetalPaint({
    required this.core,
    required this.body,
    required this.tip,
    this.vein,
    this.veins = 5,
    this.veinAlpha = .16,
    this.rim = .35,
    this.shadow = .34,
    this.coreStop = .06,
    this.bodyStop = .5,
  });

  /// Colour where the petal meets the heart of the flower.
  final Color core;
  final Color body;
  final Color tip;
  final Color? vein;
  final int veins;
  final double veinAlpha;
  final double rim;
  final double shadow;
  final double coreStop;
  final double bodyStop;
}

/// Paints one petal at the current canvas origin. [light] runs from -1 (turned away) to 1 (facing the
/// light).
///
/// No blur and no clip on purpose: both cost an extra render pass per petal, and a peony has 52. The
/// shadow is two stacked silhouettes, the shading is the petal's own path filled again.
void paintPetal(Canvas canvas, PetalShape shape, PetalPaint paint, {int seed = 1, double light = 0}) {
  final path = petalPath(shape, seed: seed);
  final l = shape.length, w = shape.width;

  if (paint.shadow > 0) {
    for (var i = 2; i >= 1; i--) {
      canvas.drawPath(
        path.shift(Offset(0, l * .028 * i)),
        Paint()..color = Color.from(alpha: paint.shadow * (i == 2 ? .3 : .42), red: .05, green: 0, blue: .04),
      );
    }
  }

  final lift = light * .07;
  canvas.drawPath(
    path,
    Paint()
      ..shader = Gradient.radial(
        Offset(0, -l * .02),
        l * 1.04,
        [shade(paint.core, lift * .5), shade(paint.body, lift), shade(paint.tip, lift), shade(paint.tip, lift + .04)],
        [paint.coreStop, paint.bodyStop, .88, 1],
      ),
  );

  // Fold: one side of the mid-line catches the light, the other falls away.
  canvas.drawPath(
    path,
    Paint()
      ..shader = Gradient.linear(
        Offset(-w * .55, -l * .6),
        Offset(w * .55, -l * .4),
        const [Color(0x2EFFFFFF), Color(0x00FFFFFF), Color(0x00200018), Color(0x30200018)],
        const [0, .42, .6, 1],
      ),
  );

  if (paint.veins > 0) {
    final veins = Path();
    for (var i = 0; i < paint.veins; i++) {
      final f = paint.veins == 1 ? 0.0 : (i / (paint.veins - 1) - .5) * 2;
      final reach = .9 - f.abs() * .22;
      veins
        ..moveTo(0, -l * .06)
        ..quadraticBezierTo(f * w * .46, -l * .45, f * w * .36 + shape.bend * l, -l * reach);
    }
    canvas.drawPath(
      veins,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = l * .009
        ..color = (paint.vein ?? shade(paint.body, -.18)).withValues(alpha: paint.veinAlpha),
    );
  }

  // Soft shine near the free edge.
  canvas.drawPath(
    path,
    Paint()
      ..shader = Gradient.radial(Offset(-w * .14, -l * .74), w * .3, [
        Color.from(alpha: .2 + light.clamp(0, 1) * .12, red: 1, green: 1, blue: 1),
        const Color(0x00FFFFFF),
      ]),
  );

  if (paint.rim > 0) {
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = l * .012
        ..shader = Gradient.linear(Offset(0, -l), Offset(0, -l * .35), [
          Color.from(alpha: paint.rim, red: 1, green: 1, blue: 1),
          const Color(0x00FFFFFF),
        ]),
    );
  }
}
