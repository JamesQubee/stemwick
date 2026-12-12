import 'package:material_ui/material_ui.dart';

import '../domain/bouquet.dart';
import 'flower_engine/scene.dart';
import 'flower_engine/scene_painter.dart';
import 'flower_engine/species_painter.dart';

Species speciesOf(StemKind kind) => Species.values.byName(kind.name);

StemSpec specOf(Stem stem) {
  final species = speciesOf(stem.kind);
  return StemSpec(id: stem.id, species: species, variety: defaultVarieties[species]!, seed: stem.id * 3 + 1);
}

const paperColors = {
  WrapPaper.kraft: (Color(0xFFE9DCC3), Color(0xFFC9B48F)),
  WrapPaper.ivory: (Color(0xFFF6F3EA), Color(0xFFD8D3C2)),
  WrapPaper.sage: (Color(0xFFB9CDBB), Color(0xFF8AA58F)),
  WrapPaper.night: (Color(0xFF3B4A63), Color(0xFF232F45)),
};

const ribbonColors = {
  Ribbon.raspberry: Color(0xFFD6335C),
  Ribbon.honey: Color(0xFFE0A02E),
  Ribbon.iris: Color(0xFF6A55D0),
  Ribbon.linen: Color(0xFFEDE7D8),
};

SceneStyle styleOf(WrapPaper wrap, Ribbon ribbon) {
  final (paper, shade) = paperColors[wrap]!;
  return SceneStyle(paper: paper, paperShade: shade, ribbon: ribbonColors[ribbon]!);
}

/// One set of flower stills for the whole app.
final flowerSprites = SpriteCache();
