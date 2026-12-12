import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:payflow/payflow.dart' show Refused;

import '../../../app/theme.dart';
import '../../../core/money.dart';
import '../../../shared/countdown_text.dart';
import '../../../shared/sheet_page.dart';
import '../../../shared/texts.dart';
import '../../../shared/trouble.dart';
import '../../bouquet/application/bouquet_controller.dart';
import '../../bouquet/presentation/region_button.dart';
import '../../checkout/application/payment_controller.dart';
import '../../checkout/domain/method.dart';
import '../../checkout/presentation/method_list.dart';
import '../../checkout/presentation/pay_for.dart';
import '../../orders/domain/order.dart';
import '../application/classes_controller.dart';
import '../domain/flower_class.dart';
import 'classes_screen.dart';
import 'round_table.dart';

/// Pick a seat at the table, keep it for ten minutes, leave a deposit.
class ClassScreen extends ConsumerStatefulWidget {
  const ClassScreen(this.id, {super.key});
  final String id;

  @override
  ConsumerState<ClassScreen> createState() => _ClassScreenState();
}

class _ClassScreenState extends ConsumerState<ClassScreen> {
  int? _asking;
  String? _method;
  bool _placing = false;

  void _say(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _pick(ClassSession session, int seat) async {
    if (_asking != null) return;
    setState(() => _asking = seat);
    final t = context.t;
    try {
      await ref.read(seatControllerProvider).hold(session, seat);
    } on Refused {
      if (mounted) _say(t.seatTakenNow);
    } on Exception {
      if (mounted) _say(t.offlineBody);
    } finally {
      if (mounted) setState(() => _asking = null);
    }
  }

  Future<void> _book(ClassSession session, int seat, Money deposit, String method) async {
    setState(() => _placing = true);
    final t = context.t;
    try {
      final order = await ref.read(seatControllerProvider).order(session, seat, deposit);
      if (!mounted) return;
      unawaited(payFor(context, ref, order, method));
    } on Refused {
      if (mounted) _say(t.seatTakenNow);
      ref.invalidate(sessionsProvider);
    } on Exception {
      if (mounted) _say(t.offlineBody);
    } finally {
      if (mounted) setState(() => _placing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final session = ref.watch(sessionProvider(widget.id));
    if (session == null) {
      final loading = ref.watch(sessionsProvider);
      return SheetPage(
        stage: const SizedBox.expand(),
        children: [
          const SizedBox(height: 40),
          if (loading.isLoading)
            const Center(child: CircularProgressIndicator())
          else
            Trouble(onRetry: () => ref.invalidate(sessionsProvider)),
        ],
      );
    }

    final text = Theme.of(context).textTheme;
    final region = ref.watch(regionProvider);
    final deposit = ref.watch(priceListProvider).value?.priceOf(session.item, region);
    final full = ref.watch(classInfosProvider).value?[session.item]?.priceIn(region);
    final methods = ref.watch(methodsProvider((region: region, kind: OrderKind.classSeat)));
    final offers = methods.value ?? const <MethodOffer>[];
    final method = offers.where((o) => o.code == _method).firstOrNull ?? offers.firstOrNull;
    final mine = session.mine;
    final booked = session.booked;

    return SheetPage(
      title: t.item(session.item),
      stageShare: mine == null ? .56 : .44,
      stage: Padding(
        padding: const EdgeInsets.fromLTRB(18, 46, 18, 8),
        child: RoundTable(
          session: session,
          waitingFor: _asking,
          onPick: booked != null ? null : (seat) => _pick(session, seat),
        ),
      ),
      footer: mine == null
          ? null
          : FilledButton(
              onPressed: _placing || deposit == null || method == null
                  ? null
                  : () => _book(session, mine.number, deposit, method.code),
              child: _placing
                  ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                  : Text(
                      method?.hold ?? true
                          ? t.depositHold(priceOrDash(context, deposit))
                          : t.depositPay(priceOrDash(context, deposit)),
                    ),
            ),
      children: [
        Text(
          '${dayLabel(context, session.startsAt, weekday: true)}, ${timeLabel(context, session.startsAt)}',
          style: Type.display(22, color: Palette.ink),
        ),
        const SizedBox(height: 6),
        Text(aboutClass(context, session.item), style: text.bodyLarge!.copyWith(color: Palette.inkDim)),
        const SizedBox(height: 18),
        if (booked != null) ...[
          Text(t.bookedSeat(booked.number), style: Type.ui(18, weight: 620, color: Palette.berry)),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: () => context.go('/orders'), child: Text(t.navOrders)),
        ] else if (mine == null)
          Text(t.seatPick, style: Type.ui(17, weight: 600, color: Palette.ink))
        else ...[
          if (mine.holdUntil != null)
            CountdownText(
              until: mine.holdUntil!,
              say: (left) => t.seatKept(mine.number, left),
              style: Type.ui(17, weight: 600, color: Palette.berry, digits: true),
              onEnd: () {
                _say(t.seatLost);
                ref.invalidate(sessionsProvider);
              },
            ),
          const SizedBox(height: 18),
          if (deposit != null)
            Row(
              children: [
                Expanded(child: Text(t.deposit, style: text.titleMedium)),
                Text(context.price(deposit), style: Type.ui(18, weight: 650, color: Palette.ink, digits: true)),
              ],
            ),
          if (full != null && deposit != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                t.fullPrice(context.price(Money(full.amount - deposit.amount, full.currency))),
                style: text.bodyMedium!.copyWith(color: Palette.inkDim),
              ),
            ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(child: Text(t.payTitle, style: text.titleMedium)),
              const RegionButton(),
            ],
          ),
          const SizedBox(height: 10),
          MethodList(offers: offers, chosen: method?.code, onChoose: (m) => setState(() => _method = m)),
        ],
      ],
    );
  }
}
