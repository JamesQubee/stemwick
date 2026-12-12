/// What can stand in the vase.
enum StemKind {
  peony,
  tulip,
  anemone,
  chamomile,
  lavender,
  eucalyptus;

  String get itemId => 'stem:$name';

  static StemKind? ofItem(String itemId) {
    for (final k in values) {
      if (k.itemId == itemId) return k;
    }
    return null;
  }
}

class Stem {
  const Stem(this.id, this.kind);
  final int id;
  final StemKind kind;
}

enum WrapPaper { kraft, ivory, sage, night }

enum Ribbon { raspberry, honey, iris, linen }

/// The bouquet being put together. Immutable: every change gives a new one.
class Bouquet {
  const Bouquet({this.stems = const [], this.wrap = WrapPaper.kraft, this.ribbon = Ribbon.raspberry, this._nextId = 1});

  factory Bouquet.of(Map<StemKind, int> counts, {WrapPaper wrap = WrapPaper.kraft, Ribbon ribbon = Ribbon.raspberry}) {
    var bouquet = Bouquet(wrap: wrap, ribbon: ribbon);
    for (final MapEntry(key: kind, value: count) in counts.entries) {
      for (var i = 0; i < count; i++) {
        bouquet = bouquet.add(kind);
      }
    }
    return bouquet;
  }

  static const maxStems = 25;

  final List<Stem> stems;
  final WrapPaper wrap;
  final Ribbon ribbon;
  final int _nextId;

  bool get isEmpty => stems.isEmpty;
  bool get isFull => stems.length >= maxStems;

  Map<StemKind, int> get counts {
    final out = <StemKind, int>{};
    for (final s in stems) {
      out.update(s.kind, (n) => n + 1, ifAbsent: () => 1);
    }
    return out;
  }

  Bouquet add(StemKind kind) => isFull ? this : _with(stems: [...stems, Stem(_nextId, kind)], nextId: _nextId + 1);

  Bouquet removeStem(int id) => _with(
    stems: [
      for (final s in stems)
        if (s.id != id) s,
    ],
  );

  /// Takes out the stem of this kind that was added last.
  Bouquet removeLast(StemKind kind) {
    final i = stems.lastIndexWhere((s) => s.kind == kind);
    return i < 0 ? this : removeStem(stems[i].id);
  }

  /// Swaps the flowers but keeps counting ids, so that old and new stems are never confused.
  Bouquet replaceWith(Map<StemKind, int> counts) {
    var next = Bouquet(wrap: wrap, ribbon: ribbon, nextId: _nextId);
    for (final MapEntry(key: kind, value: count) in counts.entries) {
      for (var i = 0; i < count; i++) {
        next = next.add(kind);
      }
    }
    return next;
  }

  Bouquet dressed({WrapPaper? wrap, Ribbon? ribbon}) => _with(wrap: wrap, ribbon: ribbon);

  Bouquet _with({List<Stem>? stems, WrapPaper? wrap, Ribbon? ribbon, int? nextId}) => Bouquet(
    stems: List.unmodifiable(stems ?? this.stems),
    wrap: wrap ?? this.wrap,
    ribbon: ribbon ?? this.ribbon,
    nextId: nextId ?? _nextId,
  );
}

/// Ready-made starting points.
enum Preset {
  garden({StemKind.peony: 3, StemKind.anemone: 2, StemKind.chamomile: 2, StemKind.eucalyptus: 2}),
  noon({StemKind.tulip: 7, StemKind.chamomile: 3, StemKind.eucalyptus: 1}),
  dusk({StemKind.anemone: 5, StemKind.lavender: 4, StemKind.eucalyptus: 2}),
  meadow({StemKind.chamomile: 7, StemKind.lavender: 3, StemKind.tulip: 2});

  const Preset(this.counts);
  final Map<StemKind, int> counts;
}
