import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The architecture as a rule that fails the build, not as a drawing in a document.
///
///     presentation → application → data → domain
///
/// Each layer may look to its right, never to its left. `domain` knows neither Flutter nor the network.
void main() {
  const order = ['domain', 'data', 'application', 'presentation'];
  final files = Directory('lib/features')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'));
  final import = RegExp(r'''^(?:import|export) '([^']+)'(?:\s+if \([^)]*\) '([^']+)')?''', multiLine: true);

  String? layerOf(String path) => order.where((l) => path.split('/').contains(l)).firstOrNull;

  for (final layer in order) {
    test('$layer only looks downwards', () {
      final broken = <String>[];
      var seen = 0;
      for (final file in files) {
        final path = file.path.replaceAll(r'\', '/');
        if (layerOf(path) != layer) continue;
        seen++;
        for (final m in import.allMatches(file.readAsStringSync())) {
          for (final uri in [m[1]!, ?m[2]]) {
            final target = uri.startsWith('package:') || uri.startsWith('dart:')
                ? null
                : layerOf(Uri.parse(path).resolve(uri).path);
            if (target != null && order.indexOf(target) > order.indexOf(layer)) broken.add('$path → $uri');
            final ui = RegExp('^(dart:ui|package:(flutter|material_ui|go_router|flutter_stripe)/)').hasMatch(uri);
            if (ui && (layer == 'domain' || layer == 'data')) broken.add('$path → $uri');
            if (layer == 'domain' && RegExp('^package:(http|shared_preferences|flutter_riverpod)/').hasMatch(uri)) {
              broken.add('$path → $uri');
            }
          }
        }
      }
      expect(seen, greaterThan(3));
      expect(broken, isEmpty);
    });
  }

  test('screens reach the server only through the application layer, and that only through data', () {
    final broken = <String>[];
    for (final f in files) {
      final code = f.readAsStringSync();
      final screen = f.path.contains('presentation');
      if (screen && RegExp("import '.*/data/|apiProvider").hasMatch(code)) broken.add(f.path);
      if ((screen || f.path.contains('application')) && code.contains('core/api.dart')) broken.add(f.path);
      // A controller may hand the connection to a repository, but not talk over it.
      if (RegExp(r'apiProvider\)\s*\.').hasMatch(code)) broken.add(f.path);
    }
    expect(broken, isEmpty);
  });
}
