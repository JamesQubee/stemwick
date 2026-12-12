import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:payflow/payflow.dart';

import '../../../app/theme.dart';
import '../../../core/money.dart';
import '../../../core/request_key.dart';
import '../../../l10n/strings.dart';
import '../../../shared/texts.dart';
import '../../checkout/application/payment_controller.dart';
import '../../checkout/domain/delivery.dart';
import '../../checkout/domain/method.dart';
import '../../checkout/presentation/method_list.dart';
import '../../plans/application/plans_controller.dart';
import '../application/orders_controller.dart';
import '../domain/order.dart';
import '../domain/phase.dart';
import 'qr_panel.dart';

/// What has happened and what the customer can do now.
class PhasePanel extends ConsumerWidget {
  const PhasePanel({super.key, required this.order, required this.phase});
  final Order order;
  final Phase phase;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final flow = ref.read(paymentProvider.notifier);
    String sum(int amount) => context.price(Money(amount, order.total.currency));

    switch (phase) {
      case Opening(:final tries):
        return _Say(t.startingTitle, tries > 1 ? t.startingRetry(tries) : null, busy: true);

      case AwaitCustomer(payment: final open):
        if (open.action case final QrAction qr) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Say(t.qrTitle, null),
              const SizedBox(height: 16),
              QrPanel(action: qr, expiresAt: open.expiresAt),
              const SizedBox(height: 6),
              _OtherMethod(open),
            ],
          );
        }
        return _Say(
          t.waitingTitle,
          t.waitingClosed,
          actions: [
            FilledButton(onPressed: () => unawaited(flow.goOn(open)), child: Text(t.continuePayment)),
            _OtherMethod(open),
          ],
        );

      case AskingBank(:final offline):
        return _Say(t.confirmingTitle, offline ? t.confirmingOffline : t.confirmingBody, busy: true);

      case Secured(payment: final p):
        return _secured(context, ref, p);

      case Declined(payment: final p):
        return _Say(
          t.failedTitle,
          '${t.decline(p.errorCode)} ${t.failedBody}',
          actions: [_PayAgain(order, label: t.tryAgain)],
        );

      case ChooseMethod(:final after):
        final (title, body) = switch (after?.state) {
          PaymentState.expired => (t.expiredTitle, t.expiredBody),
          PaymentState.canceled => (t.canceledTitle, t.canceledBody),
          _ => (t.payTitle, null),
        };
        return _Say(title, body, actions: [_PayAgain(order)]);

      case SentBack(payment: final p):
        // Said only when it is true: until the provider confirms, the money is still on its way.
        final back = p.refunded >= p.captured;
        return _Say(
          back ? t.surplusTitle : t.surplusGoing,
          back ? t.surplusBody(sum(p.amount)) : t.surplusGoingBody(sum(p.amount)),
          actions: [_PayAgain(order)],
        );

      case MoneyReturned(payment: final p, :final all):
        return _Say(
          all ? t.returnedTitle : t.returnedPartTitle,
          t.returnedBody(sum(p.refunded), sum(p.captured)),
          good: true,
        );

      case BookingCanceled():
        final kept = (order.secured?.captured ?? 0) > (order.secured?.refunded ?? 0);
        return _Say(t.bookingCanceledTitle, kept ? t.depositKept : t.bookingCanceledBody);

      case Unknown():
        return _Say(
          t.brokenTitle,
          t.brokenBody,
          actions: [FilledButton(onPressed: () => unawaited(flow.retry()), child: Text(t.retry))],
        );

      case CannotPay(:final code, :final detail):
        return _Say(
          t.refusedTitle,
          switch (code) {
            'order_closed' => t.refusedClosed,
            'payment_underway' => t.refusedUnderway,
            _ => t.refusedOther('${detail['code'] ?? code}'),
          },
          actions: [if (code != 'order_closed') _PayAgain(order)],
        );
    }
  }

  Widget _secured(BuildContext context, WidgetRef ref, Payment p) {
    final t = context.t;
    final price = context.price(order.total);
    switch (order.kind) {
      case OrderKind.shop:
        final slot = DeliverySlot.parse(order.detail['slot']);
        final when = slot == null ? null : slotLabel(context, slot);
        return _Say(
          t.paidTitle,
          when == null ? null : t.paidBody(when[0].toLowerCase() + when.substring(1)),
          good: true,
        );
      case OrderKind.plan:
        return _Say(
          t.planPaidTitle,
          t.planPaidBody,
          good: true,
          actions: [
            FilledButton(
              onPressed: () {
                // The tab behind this page last heard that there is no plan.
                ref.invalidate(currentPlanProvider);
                context.go('/weekly');
              },
              child: Text(t.planOpen),
            ),
          ],
        );
      case OrderKind.classSeat:
        return _Say(
          t.authorizedTitle,
          p.state == PaymentState.authorized ? t.authorizedBody(price) : t.depositPaidBody(price),
          good: true,
          actions: [_CancelBooking(order)],
        );
    }
  }
}

extension DeclineText on Strings {
  String decline(String? code) => switch (code) {
    'insufficient_funds' => declineFunds,
    'expired_card' => declineExpired,
    'incorrect_cvc' => declineCvc,
    'authentication_required' || 'payment_intent_authentication_failure' => declineAuth,
    _ => declineGeneric,
  };
}

/// Headline, explanation, what can be done.
class _Say extends StatelessWidget {
  const _Say(this.title, this.body, {this.busy = false, this.good = false, this.actions = const []});
  final String title;
  final String? body;
  final bool busy;
  final bool good;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        liveRegion: true,
        header: true,
        child: Text(title, style: Type.display(25, color: good ? Palette.leaf : Palette.ink)),
      ),
      if (body != null) ...[const SizedBox(height: 8), Text(body!, style: Theme.of(context).textTheme.bodyLarge)],
      if (busy) ...[
        const SizedBox(height: 18),
        const ClipRRect(
          borderRadius: BorderRadius.all(Radius.circular(3)),
          child: LinearProgressIndicator(color: Palette.berry, backgroundColor: Palette.line, minHeight: 5),
        ),
      ],
      for (final (i, a) in actions.indexed) ...[SizedBox(height: i == 0 ? 18 : 8), a],
    ],
  );
}

/// Choose a way to pay and pay, for an order that is still open.
class _PayAgain extends ConsumerStatefulWidget {
  const _PayAgain(this.order, {this.label});
  final Order order;
  final String? label;

  @override
  ConsumerState<_PayAgain> createState() => _PayAgainState();
}

class _PayAgainState extends ConsumerState<_PayAgain> {
  String? _chosen;

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final methods = ref.watch(methodsProvider((region: order.region, kind: order.kind)));
    final offers = methods.value ?? const <MethodOffer>[];
    if (methods.isLoading && offers.isEmpty) {
      return const SizedBox(height: 120, child: Center(child: CircularProgressIndicator()));
    }
    final before = order.latest?.method;
    final chosen = _chosen ?? (offers.any((o) => o.code == before) ? before : offers.firstOrNull?.code);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MethodList(offers: offers, chosen: chosen, onChoose: (m) => setState(() => _chosen = m)),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: chosen == null ? null : () => unawaited(ref.read(paymentProvider.notifier).pay(order.id, chosen)),
          child: Text(widget.label ?? context.t.payAmount(context.price(order.total))),
        ),
      ],
    );
  }
}

class _OtherMethod extends ConsumerWidget {
  const _OtherMethod(this.open);
  final Payment open;

  @override
  Widget build(BuildContext context, WidgetRef ref) => TextButton(
    onPressed: () => unawaited(ref.read(paymentProvider.notifier).giveUp(open)),
    child: Text(context.t.otherMethod),
  );
}

class _CancelBooking extends ConsumerStatefulWidget {
  const _CancelBooking(this.order);
  final Order order;

  @override
  ConsumerState<_CancelBooking> createState() => _CancelBookingState();
}

class _CancelBookingState extends ConsumerState<_CancelBooking> {
  final _key = newRequestKey();
  bool _busy = false;

  Future<void> _cancel() async {
    setState(() => _busy = true);
    final t = context.t;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final back = await ref.read(ordersRepositoryProvider).cancelBooking(widget.order.id, key: _key);
      messenger.showSnackBar(SnackBar(content: Text(back ? t.depositBack : t.depositKept)));
      if (!mounted) return;
      ref.read(paymentProvider.notifier).clear();
      ref
        ..invalidate(orderProvider(widget.order.id))
        ..invalidate(ordersProvider);
    } on Exception {
      messenger.showSnackBar(SnackBar(content: Text(t.offlineBody)));
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) =>
      OutlinedButton(onPressed: _busy ? null : _cancel, child: Text(context.t.cancelBooking));
}
