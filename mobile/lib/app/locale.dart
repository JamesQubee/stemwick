import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'services.dart';

/// Russian for readers of Russian, English for everyone else, until the customer chooses.
class LocaleController extends Notifier<Locale> {
  static const _key = 'lang';

  @override
  Locale build() {
    final saved = ref.watch(preferencesProvider).getString(_key);
    if (saved != null) return Locale(saved);
    final device = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    return Locale(const {'ru', 'be', 'uk', 'kk'}.contains(device) ? 'ru' : 'en');
  }

  void toggle() {
    state = Locale(state.languageCode == 'ru' ? 'en' : 'ru');
    ref.read(preferencesProvider).setString(_key, state.languageCode).ignore();
  }
}

final localeProvider = NotifierProvider<LocaleController, Locale>(LocaleController.new);
