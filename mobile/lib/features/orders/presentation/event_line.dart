import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/money.dart';
import '../../../l10n/strings.dart';
import '../../../shared/texts.dart';
import '../domain/event.dart';

/// The history of a payment grows like a stem: one leaf per event, coloured by who spoke.
class EventLine extends StatelessWidget {
  const EventLine(this.event, {super.key, required this.first, required this.last, this.showOrder = false});

  final PaymentEvent event;
  final bool first;
  final bool last;
  final bool showOrder;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = dark ? Palette.onStage : Palette.ink;
    final dim = dark ? Palette.onStageDim : Palette.inkDim;
    final color = sourceColor(event.source, dark: dark);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 7),
            child: SizedBox(
              width: 62,
              child: Text(timeLabel(context, event.at, seconds: true), style: Type.ui(13, color: dim, digits: true)),
            ),
          ),
          SizedBox(
            width: 30,
            child: CustomPaint(
              painter: _LeafPainter(
                color: color,
                stem: dark ? const Color(0xFF4C6B55) : const Color(0xFF9DB5A2),
                right: event.id.isEven,
                first: first,
                last: last,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    eventText(context, event),
                    style: Type.ui(15, weight: event.moved ? 600 : 450, color: ink),
                  ),
                  Text(
                    [
                      t.source(event.source),
                      if (showOrder && event.orderNumber != null) 'SW-${event.orderNumber}',
                      if (event.moved) t.state(event.to!),
                    ].join(' · '),
                    style: Type.ui(13, color: event.moved ? color : dim),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Color sourceColor(EventSource s, {required bool dark}) => switch (s) {
  EventSource.app => dark ? Palette.onStageDim : Palette.inkDim,
  EventSource.server => dark ? Palette.leafLight : Palette.leaf,
  EventSource.provider => dark ? Palette.irisLight : Palette.iris,
  EventSource.webhook => dark ? Palette.honeyLight : Palette.honey,
  EventSource.lab => dark ? Palette.berryLight : Palette.berry,
};

class _LeafPainter extends CustomPainter {
  const _LeafPainter({
    required this.color,
    required this.stem,
    required this.right,
    required this.first,
    required this.last,
  });
  final Color color;
  final Color stem;
  final bool right;
  final bool first;
  final bool last;

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    const node = 17.0;
    final line = Paint()
      ..color = stem
      ..strokeWidth = 2;
    canvas
      ..drawLine(Offset(x, first ? node : 0), Offset(x, last ? node : size.height), line)
      ..save()
      ..translate(x, node)
      ..rotate(right ? math.pi / 3.4 : -math.pi / 3.4)
      ..drawPath(
        Path()
          ..cubicTo(-7, -5, -5, -13, 0, -17)
          ..cubicTo(5, -13, 7, -5, 0, 0),
        Paint()..color = color,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_LeafPainter old) =>
      old.color != color || old.right != right || old.first != first || old.last != last;
}

extension EventNames on Strings {
  String source(EventSource s) => switch (s) {
    EventSource.app => srcApp,
    EventSource.server => srcServer,
    EventSource.provider => srcProvider,
    EventSource.webhook => srcWebhook,
    EventSource.lab => srcLab,
  };

  String state(String code) => switch (code) {
    'created' => stCreated,
    'requires_action' => stAction,
    'processing' => stProcessing,
    'authorized' => stAuthorized,
    'paid' => stPaid,
    'partially_refunded' => stPartRefunded,
    'refunded' => stRefunded,
    'failed' => stFailed,
    'canceled' => stCanceled,
    'expired' => stExpired,
    _ => code,
  };

  String planStatus(Object? code) => switch (code) {
    'active' => planActive,
    'past_due' => planPastDue,
    'paused' => planPaused,
    'canceled' => planCanceled,
    _ => planIncomplete,
  };
}

String eventText(BuildContext context, PaymentEvent e) {
  final t = context.t;
  final d = e.detail;
  final amount = d['amount'];
  final currency = d['currency'];
  final sum = amount is int && currency is String ? context.price(Money(amount, currency)) : '';

  return switch (e.type) {
    'order.created' => t.evOrderCreated(sum),
    'payment.started' => t.evPaymentStarted(t.method('${d['method']}')),
    'request.repeated' => t.evRequestRepeated,
    'payment.opened' => t.evPaymentOpened,
    'payment.refused' => t.evPaymentRefused,
    'webhook.received' => t.evWebhookReceived('${d['event']}'),
    'webhook.repeated' => t.evWebhookRepeated(d['copy'] as int? ?? 2),
    'webhook.delayed' => t.evWebhookDelayed((d['delayMs'] as int? ?? 0) ~/ 1000),
    'webhook.lost' => t.evWebhookLost,
    'webhook.processed' => d['nothingNew'] == true ? t.evNothingNew : t.evWebhookProcessed,
    'provider.asked' => t.evProviderAsked,
    'answer.lost' => t.evAnswerLost,
    'app.killed' => t.evAppKilled,
    'payment.closed' => t.evPaymentClosed,
    'refund.asked' => t.evRefundAsked(sum),
    'refund.done' => t.evRefundDone(sum),
    'surplus.returned' => t.evSurplusReturned,
    'deposit.released' => t.evDepositReleased,
    'deposit.taken' => t.evDepositTaken,
    'plan.changed' => t.evPlanChanged(t.planStatus(d['from']), t.planStatus(d['to'])),
    'plan.renewed' => t.evPlanRenewed(sum),
    'plan.payment_failed' => t.evPlanFailed(sum),
    'plan.clock_moved' => t.evClockMoved,
    'plan.skip' => t.evPlanSkip,
    'plan.pause' => t.evPlanPause,
    'plan.resume' => t.evPlanResume,
    'plan.cancel' => t.evPlanCancel,
    _ => e.type,
  };
}
