import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/services.dart';
import 'features/checkout/application/payment_controller.dart';
import 'features/checkout/presentation/app_window.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [preferencesProvider.overrideWithValue(preferences), deviceWindowProvider.overrideWith(AppWindow.new)],
      child: const StemwickApp(),
    ),
  );
}
