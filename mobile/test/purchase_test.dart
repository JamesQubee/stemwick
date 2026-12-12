import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stemwick/app/app.dart';
import 'package:stemwick/app/services.dart';
import 'package:stemwick/core/api.dart';
import 'package:stemwick/features/bouquet/presentation/bouquet_stage.dart';
import 'package:stemwick/features/bouquet/presentation/flower_engine/scene.dart';
import 'package:stemwick/features/checkout/application/payment_controller.dart';
import 'package:stemwick/l10n/strings.dart';

import 'support/fake_shop.dart';

class _MemorySession implements SessionStore {
  String? _token;
  @override
  Future<String?> read() async => _token;
  @override
  Future<void> write(String? token) async => _token = token;
}

void main() {
  late FakeShop shop;
  setUp(() => shop = FakeShop());

  /// The whole app against the small shop. Only the network and the payment window are replaced.
  Future<void> open(
    WidgetTester tester, {
    List<bool?> bank = const [true],
    Map<String, Object> saved = const {},
    Size size = const Size(390, 844),
  }) async {
    tester.view
      ..physicalSize = size * 2
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'lang': 'en', ...saved});
    final preferences = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preferencesProvider.overrideWithValue(preferences),
          apiProvider.overrideWithValue(
            Api(base: Uri.parse('http://shop.test/'), session: _MemorySession(), client: shop.client),
          ),
          deviceWindowProvider.overrideWithValue(FakeWindow(shop, bank)),
        ],
        child: const StemwickApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  /// The flowers never stand still, so "settle" is a fixed stretch of time.
  Future<void> wait(WidgetTester tester, [int ms = 1500]) async {
    for (var t = 0; t < ms; t += 50) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// Takes the app down and lets its last timers run out.
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.tap(find.text(text).last);
    await wait(tester);
  }

  BouquetMood mood(WidgetTester tester) => tester.widget<BouquetStage>(find.byType(BouquetStage).last).mood;

  testWidgets('from the vase to a paid bouquet', (tester) async {
    await open(tester);
    await tap(tester, 'Checkout');
    expect(find.text('How to pay'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel(RegExp(r'^Pay €')).last);
    await wait(tester);
    expect(find.text('Paid. Wrapping your bouquet'), findsOneWidget);
    expect(mood(tester), BouquetMood.celebrating);
    expect(shop.payments, hasLength(1));
    await close(tester);
  });

  testWidgets('a new subscription is there at once, and a failed charge is not hidden above the scroll', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, 'Weekly');
    await tester.tap(find.bySemanticsLabel(RegExp(r'^Subscribe for')).last);
    await wait(tester);
    expect(find.text('The first bouquet is paid'), findsOneWidget);
    await tap(tester, 'To my subscription');
    expect(find.text('Active'), findsOneWidget);

    // The button for the jump is at the lower end of the page.
    await tap(tester, 'Go to the next charge');
    final notice = find.text('The card did not work, the flowers still come');
    expect(notice.hitTestable(), findsOneWidget);
    await close(tester);
  });

  testWidgets('a refused card keeps the bouquet, the second one pays', (tester) async {
    await open(tester, bank: [false, true]);
    await tap(tester, 'Checkout');
    await tester.tap(find.bySemanticsLabel(RegExp(r'^Pay €')).last);
    await wait(tester);
    expect(find.text('The payment did not go through'), findsOneWidget);
    expect(find.textContaining('not enough money'), findsOneWidget);
    expect(mood(tester), BouquetMood.hurt);
    await tap(tester, 'Pay again');
    expect(find.text('Paid. Wrapping your bouquet'), findsOneWidget);
    expect(shop.orders, hasLength(1));
    await close(tester);
  });

  testWidgets('a lost answer is asked for again with the same key', (tester) async {
    await open(tester);
    await tap(tester, 'Checkout');
    shop
      ..loseAnswersTo = '/pay'
      ..loseCount = 2;
    await tester.tap(find.bySemanticsLabel(RegExp(r'^Pay €')).last);
    await wait(tester, 400);
    expect(find.textContaining('You will not be charged twice'), findsOneWidget);
    expect(mood(tester), BouquetMood.breathing);
    await wait(tester, 4000);
    expect(find.text('Paid. Wrapping your bouquet'), findsOneWidget);
    expect(shop.log.where((l) => l.endsWith('/pay')), hasLength(3));
    expect(shop.payments, hasLength(1), reason: 'three requests, one payment');
    await close(tester);
  });

  testWidgets('killed while paying: the next start finds the result', (tester) async {
    // An order that was paid while the app was dead. The phone only remembers that it had asked.
    shop.client.close();
    await open(tester);
    await tap(tester, 'Checkout');
    await tester.tap(find.bySemanticsLabel(RegExp(r'^Pay €')).last);
    await wait(tester);
    final payment = shop.payments.values.single;
    await close(tester);

    await open(
      tester,
      bank: const [],
      saved: {
        'pending_payment': jsonEncode({
          'orderId': payment['orderId'],
          'method': 'card',
          'requestKey': shop.keys.keys.single,
          'paymentId': payment['id'],
        }),
      },
    );
    await wait(tester);
    expect(find.text('Paid. Wrapping your bouquet'), findsOneWidget);
    expect(shop.payments, hasLength(1));
    await close(tester);
  });

  testWidgets('a price that changed meanwhile is shown, not charged', (tester) async {
    await open(tester);
    await tap(tester, 'Checkout');
    shop.peonyNow = 900;
    await tester.tap(find.bySemanticsLabel(RegExp(r'^Pay €')).last);
    await wait(tester, 800);
    expect(find.textContaining('The price has changed to €33.70'), findsOneWidget);
    expect(shop.orders, isEmpty);
    await wait(tester, 800);
    expect(find.bySemanticsLabel('Pay €33.70'), findsWidgets);
    await wait(tester, 5000);
    await close(tester);
  });

  for (final lang in ['en', 'ru']) {
    testWidgets('a small phone with large letters: nothing is cut off ($lang)', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.35;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(tester, size: const Size(340, 640), saved: {'lang': lang});
      // An overflow is an exception in a test, so walking through the screens is the check.
      final t = lookupStrings(Locale(lang));
      await tap(tester, t.toCheckout);
      await tester.tap(find.bySemanticsLabel(RegExp(lang == 'en' ? '^Pay €' : '^Оплатить \\d')).last);
      await wait(tester);
      expect(find.text(t.paidTitle), findsOneWidget);
      await tester.tap(find.byTooltip(t.back));
      await wait(tester);
      for (final tab in [t.navWeekly, t.navClasses, t.navOrders]) {
        await tap(tester, tab);
      }
      await close(tester);
    });
  }
}
