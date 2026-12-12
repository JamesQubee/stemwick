import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/bouquet/presentation/builder_screen.dart';
import '../features/checkout/presentation/checkout_screen.dart';
import '../features/classes/presentation/class_screen.dart';
import '../features/classes/presentation/classes_screen.dart';
import '../features/lab/presentation/lab_panel.dart';
import '../features/orders/presentation/order_screen.dart';
import '../features/orders/presentation/orders_screen.dart';
import '../features/plans/presentation/weekly_screen.dart';
import 'services.dart';
import 'shell.dart';

final routerProvider = Provider<GoRouter>((ref) {
  StatefulShellBranch tab(String path, Widget screen) => StatefulShellBranch(
    routes: [GoRoute(path: path, builder: (_, _) => screen)],
  );
  final router = GoRouter(
    navigatorKey: ref.watch(navigatorKeyProvider),
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (_, _, tabs) => Shell(tabs: tabs),
        branches: [
          tab('/', const BuilderScreen()),
          tab('/weekly', const WeeklyScreen()),
          tab('/classes', const ClassesScreen()),
          tab('/orders', const OrdersScreen()),
        ],
      ),
      GoRoute(path: '/checkout', builder: (_, _) => const CheckoutScreen()),
      GoRoute(path: '/lab', builder: (_, _) => const LabScreen()),
      GoRoute(path: '/classes/:id', builder: (_, state) => ClassScreen(state.pathParameters['id']!)),
      GoRoute(
        path: '/orders/:id',
        // A new order is a new page: its flowers must not inherit the last one's.
        builder: (_, state) => OrderScreen(state.pathParameters['id']!, key: ValueKey(state.pathParameters['id'])),
      ),
    ],
    errorBuilder: (_, _) => const OrdersScreen(),
  );
  ref.onDispose(router.dispose);
  return router;
});
