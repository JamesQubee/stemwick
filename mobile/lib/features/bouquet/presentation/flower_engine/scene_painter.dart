import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import 'petal.dart';
import 'scene.dart';
import 'species_painter.dart';

/// Rasterised heads and leaves.
///
/// Opening is stored as [frames] stills per variety and cross-faded, so a frame on screen costs two
/// textured quads per flower whatever the flower looks like. Stills are made on first use, at most
/// [perPaint] per painted frame, so a new variety never causes a long stall.
class SpriteCache {
  static const extent = 1.75;
  static const frames = 13;
  static const perPaint = 2;

  /// Two natural variants per variety are enough to avoid twins standing side by side.
  static int variantOf(int seed) => seed % 2 + 1;

  final Map<Object, ui.Image> _images = {};
  int _budget = perPaint;

  void beginPaint() => _budget = perPaint;

  ui.Image? head(Species species, Variety variety, int seed, int frame, double pixels) {
    // Only the fully open still is ever looked at for long; the others can be smaller.
    final size = frame == frames - 1 ? _bucket(pixels) : _bucket(math.min(pixels, 300));
    final variant = variantOf(seed);
    return _make((species, variety.body.toARGB32(), variant, frame, size), size, size, (c) {
      c.translate(size / 2, size / 2);
      c.scale(size / (extent * 2));
      paintHead(c, species, variety, frame / (frames - 1), seed: variant);
    });
  }

  ui.Image? leaf({required bool tulip, required bool right, required double pixels}) {
    final h = _bucket(pixels), w = h ~/ 2;
    return _make(('leaf', tulip, right, h), w, h, (c) {
      c.translate(w / 2, h * .96);
      c.scale(h * .9);
      paintPetal(
        c,
        PetalShape(length: 1, width: tulip ? .22 : .44, belly: .42, roundness: .85, bend: right ? .12 : -.12),
        const PetalPaint(
          core: Color(0xFF1F4A2B),
          body: Color(0xFF3F7A42),
          tip: Color(0xFF79AF5E),
          veins: 3,
          veinAlpha: .3,
          shadow: .22,
          rim: .2,
        ),
        light: right ? -.6 : .6,
      );
    });
  }

  static int _bucket(double pixels) => ((pixels / 64).ceil() * 64).clamp(64, 768);

  ui.Image? _make(Object key, int w, int h, void Function(Canvas) draw) {
    final known = _images[key];
    if (known != null) return known;
    if (_budget <= 0) return null;
    _budget--;
    final rec = ui.PictureRecorder();
    draw(Canvas(rec));
    final pic = rec.endRecording();
    final img = pic.toImageSync(w, h);
    pic.dispose();
    return _images[key] = img;
  }

  /// Makes the stills of a variety ahead of time. Returns false once there is nothing left to make.
  bool warm(Species species, Variety variety, int seed, double pixels) {
    for (var f = frames - 1; f >= 0; f--) {
      final before = _images.length;
      beginPaint();
      head(species, variety, seed, f, pixels);
      if (_images.length > before) return true;
    }
    return false;
  }

  void dispose() {
    for (final i in _images.values) {
      i.dispose();
    }
    _images.clear();
  }
}

@immutable
class SceneStyle {
  const SceneStyle({
    this.paper = const Color(0xFFE9DCC3),
    this.paperShade = const Color(0xFFC9B48F),
    this.ribbon = const Color(0xFFD6335C),
    this.glass = const Color(0xFFCFE6DC),
    this.light = const Color(0xFFFFE9C4),
  });

  final Color paper;
  final Color paperShade;
  final Color ribbon;
  final Color glass;
  final Color light;
}

class BouquetPainter extends CustomPainter {
  BouquetPainter(
    this.scene,
    this.cache, {
    this.style = const SceneStyle(),
    this.mouthY = .7,
    this.unit,
    this.pixelRatio = 2,
  }) : super(repaint: scene);

  final BouquetScene scene;
  final SpriteCache cache;
  final SceneStyle style;

  /// Where the vase mouth sits, as a share of the height.
  final double mouthY;

  /// Pixels per scene unit; by default taken from the box.
  final double? unit;
  final double pixelRatio;

  static double unitFor(Size size) => math.min(size.width / 3.1, size.height / 4.15);

  /// Where a point of the widget lies in the scene.
  static Offset toScene(Offset p, Size size, double zoom, {double mouthY = .7}) =>
      (p - originFor(size, mouthY)) / (unitFor(size) * zoom);

  static Offset originFor(Size size, double mouthY) => Offset(size.width / 2, size.height * mouthY);

  @override
  void paint(Canvas canvas, Size size) {
    cache.beginPaint();
    final u = (unit ?? unitFor(size)) * scene.zoom;
    final o = originFor(size, mouthY);
    canvas.save();
    canvas.translate(o.dx, o.dy);
    canvas.scale(u);

    final vaseAlpha = 1 - smooth(.0, .45, scene.wrap);
    final paperIn = smooth(.28, .8, scene.wrap);
    // The bouquet is lifted out of the vase while the paper closes around it.
    final lift = -.34 * smooth(0, .4, scene.wrap) + .2 * smooth(.45, .9, scene.wrap);

    _halo(canvas);
    _floor(canvas, vaseAlpha, paperIn);
    if (vaseAlpha > 0) _vaseBack(canvas, vaseAlpha);
    canvas.save();
    canvas.translate(0, lift);
    if (paperIn > 0) _paperBack(canvas, paperIn);
    _stems(canvas, u);
    _heads(canvas, u);
    if (paperIn > 0) _paperFront(canvas, paperIn);
    canvas.restore();
    if (vaseAlpha > 0) _vaseFront(canvas, vaseAlpha);
    _petals(canvas);
    canvas.restore();
  }

  void _halo(Canvas canvas) {
    if (scene.glow <= .01) return;
    canvas.drawCircle(
      const Offset(0, -1.6),
      2.4,
      Paint()
        ..shader = ui.Gradient.radial(const Offset(0, -1.6), 2.4, [
          style.light.withValues(alpha: .3 * scene.glow),
          style.light.withValues(alpha: 0),
        ]),
    );
  }

  void _floor(Canvas canvas, double vase, double paper) {
    final a = math.max(vase, paper * .8);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(.06, 1.02), width: 1.7, height: .26),
      Paint()
        ..shader = ui.Gradient.radial(
          const Offset(.06, 1.02),
          .85,
          [Color.from(alpha: .5 * a, red: 0, green: 0, blue: 0), const Color(0x00000000)],
          null,
          TileMode.clamp,
          (Matrix4.identity()
                ..translateByDouble(.06, 1.02, 0, 1)
                ..scaleByDouble(1, .16, 1, 1)
                ..translateByDouble(-.06, -1.02, 0, 1))
              .storage,
        ),
    );
  }

  // --- vase -----------------------------------------------------------------------------------------

  static const _rim = .38, _belly = .46, _foot = .31, _bottom = 1.0;

  Path _vaseShape([double inset = 0]) {
    final r = _rim - inset, b = _belly - inset, f = _foot - inset, y = _bottom - inset;
    return Path()
      ..moveTo(-r, 0)
      ..cubicTo(-r * .94, .16, -b, .28, -b, .52)
      ..cubicTo(-b, .78, -f * 1.1, y * .9, -f, y)
      ..quadraticBezierTo(0, y + .07, f, y)
      ..cubicTo(f * 1.1, y * .9, b, .78, b, .52)
      ..cubicTo(b, .28, r * .94, .16, r, 0)
      ..close();
  }

  double get _waterY => .27 + scene.wave * .05;

  void _vaseBack(Canvas canvas, double a) {
    canvas.drawPath(
      _vaseShape(),
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(-.46, 0),
          const Offset(.46, 0),
          [
            style.glass.withValues(alpha: .2 * a),
            style.glass.withValues(alpha: .05 * a),
            style.glass.withValues(alpha: .13 * a),
          ],
          const [0, .5, 1],
        ),
    );
    canvas.save();
    canvas.clipPath(_vaseShape(.035));
    final y = _waterY;
    canvas.drawRect(
      Rect.fromLTRB(-.6, y, .6, 1.2),
      Paint()
        ..shader = ui.Gradient.linear(Offset(0, y), const Offset(0, 1.05), [
          const Color(0xFF9CCBBE).withValues(alpha: .3 * a),
          const Color(0xFF4E8577).withValues(alpha: .46 * a),
        ]),
    );
    canvas.restore();
    // Far half of the rim.
    canvas.drawArc(
      Rect.fromCenter(center: Offset.zero, width: _rim * 2, height: .15),
      math.pi,
      math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .018
        ..color = style.glass.withValues(alpha: .45 * a),
    );
  }

  void _vaseFront(Canvas canvas, double a) {
    final y = _waterY;
    final slope = scene.wave * .12 + scene.tilt * .04;
    canvas.save();
    canvas.clipPath(_vaseShape(.03));
    canvas.save();
    canvas.translate(0, y);
    canvas.rotate(slope);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: .84, height: .1 + scene.wave.abs() * .03),
      Paint()
        ..shader = ui.Gradient.linear(const Offset(-.4, 0), const Offset(.4, 0), [
          const Color(0xFFDDF3EA).withValues(alpha: .5 * a),
          const Color(0xFF8DBDB0).withValues(alpha: .22 * a),
        ]),
    );
    canvas.restore();
    // Reflections: a window on the left, a thin line on the right.
    canvas.drawPath(
      Path()
        ..moveTo(-.33, .16)
        ..cubicTo(-.42, .34, -.42, .62, -.32, .86)
        ..lineTo(-.25, .84)
        ..cubicTo(-.34, .6, -.34, .36, -.26, .17)
        ..close(),
      Paint()..color = Color.from(alpha: .26 * a, red: 1, green: 1, blue: 1),
    );
    canvas.drawPath(
      Path()
        ..moveTo(.36, .24)
        ..quadraticBezierTo(.43, .52, .31, .84),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .022
        ..strokeCap = StrokeCap.round
        ..color = Color.from(alpha: .26 * a, red: 1, green: 1, blue: 1),
    );
    canvas.restore();
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .014
      ..color = style.glass.withValues(alpha: .38 * a);
    canvas.drawPath(_vaseShape(), edge);
    canvas.drawArc(
      Rect.fromCenter(center: Offset.zero, width: _rim * 2, height: .15),
      0,
      math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .026
        ..strokeCap = StrokeCap.round
        ..color = style.glass.withValues(alpha: .8 * a),
    );
  }

  // --- flowers --------------------------------------------------------------------------------------

  void _stems(Canvas canvas, double u) {
    for (final b in scene.stems) {
      final head = _neck(b);
      final n = b.spec.seed % 11 / 10 - .5;
      final side = head.dx.clamp(-1.6, 1.6);
      final tight = 1 - smooth(.3, .8, scene.wrap) * .55;
      // Stems cross at the mouth and spread again at the foot, as in a hand-tied bunch.
      final mouth = Offset((side * .16 + n * .16).clamp(-.27, .27) * tight, .02);
      final foot = Offset((-side * .14 - n * .22).clamp(-.26, .26) * tight, .9 + n.abs() * .06);
      final path = stemPath(foot, mouth, head);
      final width = isLine(b.spec.species) ? .034 : .05;
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFF2C5A33).withValues(alpha: b.alpha),
      );
      canvas.drawPath(
        path.shift(Offset(-width * .18, 0)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width * .36
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFF7FB069).withValues(alpha: .8 * b.alpha),
      );
      if (!isLine(b.spec.species)) _leaf(canvas, b, mouth, head, u);
    }
  }

  void _leaf(Canvas canvas, StemBody b, Offset mouth, Offset head, double u) {
    final s = b.spec.seed;
    final right = s.isEven;
    final side = right ? 1.0 : -1.0;
    final at = Offset.lerp(mouth, head, .34 + s % 5 * .05)!;
    final grow = smooth(.1, .7, b.bloom);
    if (grow <= 0) return;
    final tulip = b.spec.species == Species.tulip;
    final length = (tulip ? 1.0 : .56) * grow;
    final img = cache.leaf(tulip: tulip, right: right, pixels: (tulip ? 1.0 : .56) * u * pixelRatio / .9);
    if (img == null) return;
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(side * (tulip ? .5 : .95) + b.lean);
    final h = length / .9;
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      Rect.fromLTWH(-h / 4, -h * .96, h / 2, h),
      Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Color.from(alpha: clampUnit(b.alpha), red: 0, green: 0, blue: 0),
    );
    canvas.restore();
  }

  /// Line flowers and tulips follow the direction of their stem.
  double _turn(StemBody b) => switch (b.spec.species) {
    Species.lavender || Species.eucalyptus => math.atan2(b.pos.dx, -b.pos.dy) * .95 + b.lean * .6,
    Species.tulip => math.atan2(b.pos.dx, -b.pos.dy) * .8 + b.lean,
    _ => 0,
  };

  /// Where the stem ends: inside the lower end of the head, however the head is turned.
  Offset _neck(StemBody b) {
    final r = headRadius(b.spec.species);
    final reach = isLine(b.spec.species) ? r * 1.3 : r * .5;
    final a = _turn(b);
    if (a == 0) return b.pos + Offset(b.pos.dx * -.05, reach);
    return b.pos + Offset(-math.sin(a) * reach, math.cos(a) * reach);
  }

  void _heads(Canvas canvas, double u) {
    for (final b in scene.stems) {
      final s = b.spec.species;
      final r = headRadius(s);
      canvas.save();
      canvas.translate(b.pos.dx, b.pos.dy);
      if (isLine(s) || s == Species.tulip) {
        canvas.rotate(_turn(b));
      } else {
        // Open heads turn outwards: squash them along the direction they face.
        final out = Offset(b.pos.dx, (b.pos.dy + 1.5) * .9);
        final d = out.distance.clamp(0.0, 1.0);
        final a = math.atan2(out.dy, out.dx);
        canvas.rotate(a);
        canvas.scale(1 - .24 * d, 1);
        canvas.rotate(-a + b.lean * .8 + (b.spec.seed % 7 - 3) * .09);
      }
      final breath = scene.mood == BouquetMood.breathing && isLine(s) ? math.sin(scene.time * 3.2) * .02 : 0.0;
      final pop = 1 + math.sin(clampUnit((b.age - .2) / .9) * math.pi) * .07 + breath;
      canvas.scale(r * pop);
      _bloom(canvas, b, r * u * SpriteCache.extent * 2 * pixelRatio);
      canvas.restore();
    }
  }

  void _bloom(Canvas canvas, StemBody b, double pixels) {
    final at = clampUnit(b.bloom) * (SpriteCache.frames - 1);
    var lower = at.floor();
    var mix = at - lower;
    ui.Image? still(int frame) => cache.head(b.spec.species, b.spec.variety, b.spec.seed, frame, pixels);
    var base = still(lower);
    var shown = lower;
    if (base == null) {
      // Not made yet: the closest still that exists stands in for a frame or two.
      for (var d = 1; d < SpriteCache.frames && base == null; d++) {
        if (lower - d >= 0) base = still(shown = lower - d);
        if (base == null && lower + d < SpriteCache.frames) base = still(shown = lower + d);
      }
      mix = 0;
      if (base == null) return;
    }
    const e = SpriteCache.extent;
    double spread(double frame) => headSpread(b.spec.species, frame / (SpriteCache.frames - 1));
    final now = spread(at);
    void draw(ui.Image img, int frame, double alpha) => canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      Rect.fromCircle(center: Offset.zero, radius: e * now / spread(frame.toDouble())),
      Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Color.from(alpha: clampUnit(alpha * b.alpha), red: 0, green: 0, blue: 0),
    );
    draw(base, shown, 1);
    if (mix > .02 && lower + 1 < SpriteCache.frames) {
      final next = still(lower + 1);
      if (next != null) draw(next, lower + 1, mix);
    }
  }

  // --- wrapping paper -------------------------------------------------------------------------------

  /// Paper is cut to the bouquet: a single flower gets a narrow cone.
  double get _cut => (scene.girth / 1.25).clamp(.55, 1.2);

  void _paperBack(Canvas canvas, double t) {
    final g = _cut;
    final w = lerp(.2, 1.3 * g, t), top = lerp(.2, -.62 - .84 * g, t);
    final path = Path()
      ..moveTo(-.12, .62)
      ..lineTo(-w, top + .2)
      ..quadraticBezierTo(-w * .5, top - .24, -w * .1, top - .05)
      ..quadraticBezierTo(w * .5, top - .34, w, top + .14)
      ..lineTo(.12, .62)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(-w, top),
          const Offset(.4, .7),
          [shade(style.paper, -.06), style.paperShade, shade(style.paperShade, -.1)],
          const [0, .55, 1],
        ),
    );
  }

  void _paperFront(Canvas canvas, double t) {
    final g = _cut;
    final w = lerp(.16, 1.16 * g, t), top = lerp(.4, -.3 - .5 * g, t);
    Path flap(double s) => Path()
      ..moveTo(-s * .1, .66)
      ..quadraticBezierTo(s * w * .5, .1, s * w, top)
      ..quadraticBezierTo(s * w * .55, top + .3, s * w * .08 - s * .22, top + .62)
      ..quadraticBezierTo(-s * .3, .2, -s * .2, .66)
      ..close();
    void drawFlap(double s, Color a, Color b) {
      final p = flap(s);
      for (var i = 4; i >= 1; i--) {
        canvas.drawPath(
          p.shift(Offset(.008 * i, .016 * i)),
          Paint()..color = Color.from(alpha: .1 * t, red: .1, green: .04, blue: 0),
        );
      }
      canvas.drawPath(p, Paint()..shader = ui.Gradient.linear(Offset(s * w, top), Offset(-s * .2, .6), [a, b]));
      canvas.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .012
          ..color = const Color(0x55FFFFFF),
      );
    }

    drawFlap(1, shade(style.paper, -.02), shade(style.paperShade, -.04));
    drawFlap(-1, shade(style.paper, .04), style.paperShade);

    // Cut stems under the tie, then the ribbon.
    final tie = smooth(.75, 1, scene.wrap);
    if (tie <= 0) return;
    final band = Rect.fromCenter(center: const Offset(0, .58), width: .46, height: .13 * tie);
    canvas.drawRRect(
      RRect.fromRectAndRadius(band, const Radius.circular(.05)),
      Paint()
        ..shader = ui.Gradient.linear(
          band.centerLeft,
          band.centerRight,
          [shade(style.ribbon, -.1), shade(style.ribbon, .08), shade(style.ribbon, -.12)],
          const [0, .4, 1],
        ),
    );
    for (final s in const [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(0, .58);
      canvas.rotate(s * 1.28);
      paintPetal(
        canvas,
        PetalShape(length: .46 * tie, width: .3 * tie, belly: .62, roundness: .55),
        PetalPaint(
          core: shade(style.ribbon, -.14),
          body: style.ribbon,
          tip: shade(style.ribbon, .1),
          veins: 2,
          rim: .3,
        ),
        light: -s,
      );
      canvas.restore();
      canvas.save();
      canvas.translate(0, .6);
      canvas.rotate(math.pi - s * .42);
      paintPetal(
        canvas,
        PetalShape(length: .62 * tie, width: .13 * tie, belly: .8, roundness: .35, bend: s * .12, notch: .12),
        PetalPaint(
          core: shade(style.ribbon, -.14),
          body: shade(style.ribbon, -.03),
          tip: shade(style.ribbon, .05),
          veins: 0,
          rim: .2,
          shadow: .2,
        ),
        light: -s * .5,
      );
      canvas.restore();
    }
    canvas.drawCircle(
      const Offset(0, .58),
      .085 * tie,
      Paint()
        ..shader = ui.Gradient.radial(const Offset(-.03, .55), .12, [
          shade(style.ribbon, .14),
          shade(style.ribbon, -.08),
        ]),
    );
  }

  void _petals(Canvas canvas) {
    for (final p in scene.petals) {
      final fade = 1 - smooth(3.6, 5, p.age);
      canvas.save();
      canvas.translate(p.pos.dx, p.pos.dy);
      canvas.rotate(p.spin);
      canvas.scale(1, .55 + .45 * math.sin(p.age * 3.4 + p.seed).abs());
      canvas.drawPath(
        petalPath(
          PetalShape(length: p.size, width: p.size * .8, belly: .64, roundness: .5),
          seed: p.seed,
        ),
        Paint()
          ..shader = ui.Gradient.linear(Offset.zero, Offset(0, -p.size), [
            shade(p.color, -.12).withValues(alpha: fade),
            shade(p.color, .06).withValues(alpha: fade),
          ]),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(BouquetPainter old) =>
      old.scene != scene || old.style != style || old.unit != unit || old.mouthY != mouthY;
}
