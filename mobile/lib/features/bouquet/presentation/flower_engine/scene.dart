import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'petal.dart';
import 'species_painter.dart';

/// What the payment is doing, as the flowers show it.
enum BouquetMood { calm, breathing, celebrating, hurt, wrapped }

/// One stem as the scene needs it. [seed] fixes its small irregularities.
@immutable
class StemSpec {
  const StemSpec({required this.id, required this.species, required this.variety, required this.seed});

  final int id;
  final Species species;
  final Variety variety;
  final int seed;
}

class StemBody {
  StemBody(this.spec, this.pos) : target = pos;

  final StemSpec spec;

  /// Head position relative to the vase mouth, in scene units (about 1 unit = 100 px on a phone).
  Offset pos;
  Offset vel = Offset.zero;
  Offset target;
  double bloom = 0;
  double depth = 0;
  double lean = 0;
  double age = 0;
  bool leaving = false;
  double alpha = 1;
}

class LoosePetal {
  LoosePetal(this.pos, this.vel, this.color, this.seed, this.size);

  Offset pos;
  Offset vel;
  final Color color;
  final int seed;
  final double size;
  double age = 0;
  double spin = 0;
}

double headRadius(Species s) => switch (s) {
  Species.peony => .44,
  Species.anemone => .36,
  Species.tulip => .27,
  Species.chamomile => .25,
  Species.lavender => .3,
  Species.eucalyptus => .4,
};

bool isLine(Species s) => s == Species.lavender || s == Species.eucalyptus;

/// Places stems the way a florist would: tall line flowers fan out behind, the largest blooms sit in
/// the middle of a dome, small ones fill its edge. Pure function, so it can be tested without a canvas.
Map<int, (Offset, double)> arrange(List<StemSpec> stems) {
  final out = <int, (Offset, double)>{};
  final lines = [
    for (final s in stems)
      if (isLine(s.species)) s,
  ];
  final blooms =
      [
        for (final s in stems)
          if (!isLine(s.species)) s,
      ]..sort((a, b) {
        final d = headRadius(b.species).compareTo(headRadius(a.species));
        return d != 0 ? d : a.id.compareTo(b.id);
      });

  final m = blooms.length;
  final spread = .34 + .2 * math.sqrt(math.max(0, m - 1));
  for (var i = 0; i < m; i++) {
    final r = m == 1 ? 0.0 : math.sqrt((i + .25) / m);
    final a = i * 2.39996 + .9;
    final x = math.cos(a) * r * spread * 1.18;
    final y = -1.24 - spread * .42 + math.sin(a) * r * spread * .86;
    // Lower heads are nearer to the viewer.
    out[blooms[i].id] = (Offset(x, y), .4 + math.sin(a) * r * .5 + r * .1);
  }

  final l = lines.length;
  for (var i = 0; i < l; i++) {
    // Centre out: 0, +1, -1, +2, -2 ...
    final step = (i + 1) ~/ 2 * (i.isOdd ? 1 : -1);
    final fan = l == 1 ? .16 : step / math.max(1, l / 2) * (.3 + .05 * math.min(m, 6)) + .04;
    final reach = 1.8 + .17 * math.sqrt(m.toDouble()) - fan.abs() * .3;
    out[lines[i].id] = (Offset(math.sin(fan) * reach, -math.cos(fan) * reach + .1), -1 + fan.abs() * .1);
  }
  return out;
}

/// The living part: springs, breeze, opening buds, water and loose petals. Knows nothing about widgets.
class BouquetScene extends ChangeNotifier {
  final List<StemBody> stems = [];
  final List<LoosePetal> petals = [];
  final math.Random _rnd = math.Random(7);

  double time = 0;

  /// -1..1, from the accelerometer or the pointer.
  double tilt = 0;
  double _tiltNow = 0;

  /// Water surface: height offset and slope, both springy.
  double wave = 0;
  double _waveV = 0;

  /// 0 = in the vase, 1 = wrapped in paper with a ribbon.
  double wrap = 0;
  double _wrapTarget = 0;
  double glow = 0;

  /// A large bouquet is shown from further away, so that it always fits.
  double zoom = 1;
  double _zoomTarget = 1;

  /// Half-width of the bouquet in scene units; the wrapping paper is cut to it.
  double girth = .5;

  BouquetMood mood = BouquetMood.calm;

  /// Reduced motion: no breeze, no loose petals; stems still go where they belong.
  bool still = false;

  void sync(List<StemSpec> specs, {Offset? dropAt}) {
    final wanted = {for (final s in specs) s.id};
    for (final b in stems) {
      if (!wanted.contains(b.spec.id)) b.leaving = true;
    }
    for (final s in specs) {
      if (stems.any((b) => b.spec.id == s.id && !b.leaving)) continue;
      final from = dropAt ?? Offset((_rnd.nextDouble() - .5) * 1.2, -2.9);
      stems.add(StemBody(s, from)..vel = const Offset(0, 1.5));
      _waveV += 2.6;
      // Neighbours make room.
      for (final b in stems) {
        final d = b.pos - from;
        if (d.distance < 1.2 && b.spec.id != s.id) b.vel += d / (d.distance + .2) * .7;
      }
    }
    final layout = arrange([
      for (final b in stems)
        if (!b.leaving) b.spec,
    ]);
    for (final b in stems) {
      final slot = layout[b.spec.id];
      if (slot != null) {
        b.target = slot.$1;
        b.depth = slot.$2;
      } else {
        b.target = b.pos.translate(0, -1.4);
      }
    }
    stems.sort((a, b) => a.depth.compareTo(b.depth));
    var top = 1.0, side = .4;
    for (final b in stems) {
      if (b.leaving) continue;
      final r = headRadius(b.spec.species) * (isLine(b.spec.species) ? 1.35 : 1.0);
      top = math.max(top, -b.target.dy + r);
      side = math.max(side, b.target.dx.abs() + r * (isLine(b.spec.species) ? .6 : 1));
    }
    _zoomTarget = math.min(1, math.min(2.85 / top, 1.5 / side));
    girth = side;
    notifyListeners();
  }

  /// The head under a finger, front-most first.
  StemBody? at(Offset p) {
    for (final b in stems.reversed) {
      if (!b.leaving && (b.pos - p).distance < headRadius(b.spec.species) * .95) return b;
    }
    return null;
  }

  /// Skips everything that is still moving: the picture as it will be once all is done.
  void settle() {
    petals.clear();
    for (final b in stems) {
      b
        ..pos = b.target
        ..vel = Offset.zero
        ..bloom = 1
        ..age = 5;
    }
    wrap = _wrapTarget;
    zoom = _zoomTarget;
    notifyListeners();
  }

  void setMood(BouquetMood m) {
    if (m == mood) return;
    mood = m;
    switch (m) {
      case BouquetMood.wrapped:
        _wrapTarget = 1;
      case BouquetMood.celebrating:
        _wrapTarget = 1;
        _scatter(26, up: true);
      case BouquetMood.hurt:
        _scatter(1);
        for (final b in stems) {
          b.vel += Offset((_rnd.nextDouble() - .5) * 1.4, .9);
        }
      case BouquetMood.calm:
        _wrapTarget = 0;
      case BouquetMood.breathing:
        break;
    }
  }

  void poke(Offset at, [double force = 1]) {
    for (final b in stems) {
      final d = b.pos - at;
      final near = math.exp(-d.distanceSquared * 2.2);
      b.vel += (d / (d.distance + .15)) * near * 3.2 * force;
    }
  }

  void _scatter(int n, {bool up = false}) {
    if (still && n > 1) return;
    final from = [
      for (final b in stems)
        if (!isLine(b.spec.species)) b,
    ];
    if (from.isEmpty) return;
    for (var i = 0; i < n; i++) {
      final b = from[_rnd.nextInt(from.length)];
      petals.add(
        LoosePetal(
          b.pos + Offset((_rnd.nextDouble() - .5) * .4, (_rnd.nextDouble() - .5) * .3),
          up ? Offset((_rnd.nextDouble() - .5) * 3.4, -1.6 - _rnd.nextDouble() * 2.2) : const Offset(.25, -.3),
          Color.lerp(b.spec.variety.body, b.spec.variety.tip, _rnd.nextDouble())!,
          _rnd.nextInt(1000),
          .13 + _rnd.nextDouble() * .08,
        )..spin = _rnd.nextDouble() * 6,
      );
    }
  }

  bool get busy =>
      !still || petals.isNotEmpty || (wrap - _wrapTarget).abs() > .001 || stems.any((b) => b.bloom < 1 || b.leaving);

  void tick(double rawDt) {
    final dt = rawDt.clamp(0.0, 1 / 20);
    time += dt;
    _tiltNow += (tilt - _tiltNow) * (1 - math.exp(-dt * 5));

    final breath = mood == BouquetMood.breathing ? (math.sin(time * 3.2) * .5 + .5) : 0.0;
    for (final b in stems) {
      b.age += dt;
      final s = b.spec.seed;
      final height = -b.target.dy;
      final breeze = still
          ? 0.0
          : (math.sin(time * .9 + s * .7) * .035 + math.sin(time * 1.7 + s * 1.9) * .016) * height;
      final sway = Offset(breeze + _tiltNow * .16 * height, still ? 0 : math.sin(time * 1.1 + s) * .008);
      final goal = b.target + sway;
      final force = (goal - b.pos) * 46 - b.vel * 6.4;
      b.vel += force * dt;
      b.pos += b.vel * dt;
      b.lean = (b.pos.dx - b.target.dx) * .5;

      if (b.leaving) {
        b.alpha -= dt * 2.4;
        continue;
      }
      final goalBloom = switch (mood) {
        BouquetMood.breathing when !isLine(b.spec.species) => .62 + breath * .16,
        _ => b.age < .22 ? 0.0 : 1.0,
      };
      final rate = mood == BouquetMood.breathing ? 3.0 : (b.age < 2.4 && mood == BouquetMood.calm ? 1.15 : 2.2);
      final step = rate * dt;
      b.bloom += (goalBloom - b.bloom).clamp(-step, step);
    }
    stems.removeWhere((b) => b.alpha <= 0);

    zoom += (_zoomTarget - zoom) * (1 - math.exp(-dt * 4));
    _waveV += (-wave * 60 - _waveV * 3.4) * dt;
    wave += _waveV * dt;

    final ws = dt * 1.25;
    wrap += (_wrapTarget - wrap).clamp(-ws * 2, ws);
    final glowGoal = mood == BouquetMood.celebrating ? 1.0 : (mood == BouquetMood.breathing ? .35 + breath * .25 : 0.0);
    glow += (glowGoal - glow) * (1 - math.exp(-dt * 3));

    for (final p in petals) {
      p.age += dt;
      final flutter = math.sin(p.age * 4.2 + p.seed) * .9;
      p.vel = Offset(p.vel.dx * (1 - dt * 1.3) + flutter * dt * 1.6, math.min(.95, p.vel.dy + dt * 1.9));
      p.pos += p.vel * dt;
      p.spin += dt * (1.4 + math.sin(p.age * 3 + p.seed));
    }
    petals.removeWhere((p) => p.age > 5 || p.pos.dy > 1.9);
    notifyListeners();
  }
}

double clampUnit(double v) => v.clamp(0.0, 1.0);

/// Shared by the painters: a stem from the bottom of the vase to the head.
Path stemPath(Offset foot, Offset mouth, Offset head) {
  final c1 = Offset(lerp(foot.dx, mouth.dx, .9), mouth.dy + .1);
  final c2 = Offset(lerp(mouth.dx, head.dx, .42), lerp(mouth.dy, head.dy, .55));
  return Path()
    ..moveTo(foot.dx, foot.dy)
    ..quadraticBezierTo(c1.dx, c1.dy, mouth.dx, mouth.dy)
    ..quadraticBezierTo(c2.dx, c2.dy, head.dx, head.dy);
}
