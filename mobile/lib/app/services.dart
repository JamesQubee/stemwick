import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show GlobalKey, NavigatorState;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api.dart';
import '../features/bouquet/data/catalog_repository.dart';

/// The outside world, in one place. Tests replace these and nothing else.

final preferencesProvider = Provider<SharedPreferences>((_) => throw UnimplementedError('set in main()'));

/// The app's one navigator, for windows that open from outside a screen.
final navigatorKeyProvider = Provider((_) => GlobalKey<NavigatorState>());

const _configured = String.fromEnvironment('API_URL');

final apiUrlProvider = Provider<Uri>((_) {
  if (_configured.isNotEmpty) return Uri.parse('$_configured/');
  if (kIsWeb) return Uri.base.resolve('/');
  // The emulator's way to the developer's machine.
  return Uri.parse(
    defaultTargetPlatform == TargetPlatform.android ? 'http://10.0.2.2:11211/' : 'http://127.0.0.1:11211/',
  );
});

class _PrefsSession implements SessionStore {
  const _PrefsSession(this._prefs);
  final SharedPreferences _prefs;
  static const _key = 'session';
  @override
  Future<String?> read() async => _prefs.getString(_key);
  @override
  Future<void> write(String? token) => token == null ? _prefs.remove(_key) : _prefs.setString(_key, token);
}

final apiProvider = Provider<Api>((ref) {
  final api = Api(base: ref.watch(apiUrlProvider), session: _PrefsSession(ref.watch(preferencesProvider)));
  ref.onDispose(api.close);
  return api;
});

final catalogProvider = Provider((ref) => CatalogRepository(ref.watch(apiProvider)));

class AppConfig {
  const AppConfig({required this.stripeKey, required this.cardsSimulated, required this.lab});
  final String? stripeKey;
  final bool cardsSimulated;
  final bool lab;
}

final configProvider = FutureProvider<AppConfig>((ref) async {
  final json = await ref.watch(apiProvider).open('/config') as Json;
  final stripe = json['stripe']! as Json;
  return AppConfig(
    stripeKey: stripe['publishableKey'] as String?,
    cardsSimulated: stripe['simulated']! as bool,
    lab: json['lab']! as bool,
  );
});
