import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/services.dart';
import 'features/checkout/application/payment_controller.dart';
import 'features/checkout/presentation/app_window.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Addresses without a "#", so that a link to an order or to the payment lab looks like one.
  usePathUrlStrategy();
  GoRouter.optionURLReflectsImperativeAPIs = true;
  final preferences = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [preferencesProvider.overrideWithValue(preferences), deviceWindowProvider.overrideWith(AppWindow.new)],
      child: const StemwickApp(),
    ),
  );
}
