import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/checkout/application/payment_controller.dart';
import '../features/lab/presentation/lab_panel.dart';
import '../l10n/strings.dart';
import '../shared/attention.dart';
import 'frame.dart';
import 'locale.dart';
import 'router.dart';
import 'services.dart';
import 'theme.dart';

class StemwickApp extends ConsumerStatefulWidget {
  const StemwickApp({super.key});

  @override
  ConsumerState<StemwickApp> createState() => _StemwickAppState();
}

class _StemwickAppState extends ConsumerState<StemwickApp> {
  static final _light = buildTheme(Brightness.light);

  GoRouter get _router => ref.read(routerProvider);

  @override
  void initState() {
    super.initState();
    unawaited(_resumePayment());
  }

  /// The app was killed in the middle of a payment: go back to that order, and the flow finds out how
  /// it ended.
  Future<void> _resumePayment() async {
    final orderId = await ref.read(paymentProvider.notifier).resume();
    final place = '/orders/$orderId';
    if (orderId == null || !mounted || _router.state.uri.path == place) return;
    unawaited(_router.push(place));
  }

  @override
  Widget build(BuildContext context) {
    final lab = ref.watch(configProvider).value?.lab ?? false;
    return MaterialApp.router(
      title: 'Stemwick',
      debugShowCheckedModeBanner: false,
      theme: _light,
      locale: ref.watch(localeProvider),
      supportedLocales: Strings.supportedLocales,
      localizationsDelegates: const [Strings.delegate, ...GlobalMaterialLocalizations.delegates],
      routerConfig: ref.watch(routerProvider),
      builder: (context, app) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => ref.read(attentionProvider).touch(),
        onPointerHover: (_) => ref.read(attentionProvider).touch(),
        child: Frame(
          app: app!,
          // The panel stands outside the app's navigator, so it brings its own place for tooltips.
          lab: lab ? Overlay.wrap(child: LabPanel(onShow: _router.go)) : null,
        ),
      ),
    );
  }
}
