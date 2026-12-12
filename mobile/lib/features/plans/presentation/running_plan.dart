import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/services.dart';
import '../../../app/theme.dart';
import '../../../shared/texts.dart';
import '../../orders/domain/order.dart' show PlanSize;
import '../application/plans_controller.dart';
import '../domain/plan.dart';

/// A plan the customer already has: the next date, what can be changed, what was charged.
class RunningPlan extends ConsumerStatefulWidget {
  const RunningPlan(this.plan, {super.key});
  final Plan plan;

  @override
  ConsumerState<RunningPlan> createState() => _RunningPlanState();
}

class _RunningPlanState extends ConsumerState<RunningPlan> {
  bool _busy = false;

  Plan get plan => widget.plan;

  @override
  void didUpdateWidget(RunningPlan old) {
    super.didUpdateWidget(old);
    if (old.plan.status != PlanStatus.pastDue && plan.status == PlanStatus.pastDue) {
      // The notice appears above everything else; whoever has scrolled down would never see it.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final position = Scrollable.of(context).position;
        if (MediaQuery.disableAnimationsOf(context)) return position.jumpTo(0);
        unawaited(position.animateTo(0, duration: const Duration(milliseconds: 520), curve: Curves.easeOutCubic));
      });
    }
  }

  Future<void> _do(Future<void> Function(PlanController c) work) async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final sorry = context.t.offlineBody;
    try {
      await work(ref.read(planProvider.notifier));
    } on Exception {
      messenger.showSnackBar(SnackBar(content: Text(sorry)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    final t = context.t;
    final sure = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Palette.paper,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(t.planCancelSure, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 18),
              FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(t.planCancelYes)),
              const SizedBox(height: 8),
              OutlinedButton(onPressed: () => Navigator.pop(context, false), child: Text(t.planKeep)),
            ],
          ),
        ),
      ),
    );
    if (mounted && (sure ?? false)) await _do((c) => c.change(plan, PlanAction.cancel));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final text = Theme.of(context).textTheme;
    final idle = !_busy && !plan.busy;
    final lab = ref.watch(configProvider).value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (plan.status == PlanStatus.pastDue)
          _Grace(plan: plan, onPay: idle ? () => _do((c) => c.payOverdue(plan)) : null),
        _Summary(plan),
        const SizedBox(height: 14),
        Row(
          children: [
            if (plan.status == PlanStatus.paused)
              Expanded(
                child: FilledButton(
                  onPressed: idle ? () => _do((c) => c.change(plan, PlanAction.resume)) : null,
                  child: Text(t.planResume),
                ),
              )
            else if (plan.status == PlanStatus.active) ...[
              Expanded(
                flex: 3,
                child: OutlinedButton(
                  onPressed: idle && !plan.skipped ? () => _do((c) => c.change(plan, PlanAction.skip)) : null,
                  child: Text(plan.skipped ? t.planSkipped : t.planSkip, textAlign: TextAlign.center),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: OutlinedButton(
                  onPressed: idle ? () => _do((c) => c.change(plan, PlanAction.pause)) : null,
                  child: Text(t.planPause),
                ),
              ),
            ],
          ],
        ),
        if ((lab?.lab ?? false) && plan.status != PlanStatus.paused) ...[
          const SizedBox(height: 24),
          _TimeMachine(
            plan: plan,
            simulated: lab!.cardsSimulated,
            onJump: idle ? () => _do((c) => c.jump(plan)) : null,
            onBreak: idle && !plan.cardWillFail ? () => _do((c) => c.breakCard(plan)) : null,
          ),
        ],
        if (plan.bills.isNotEmpty) ...[
          const SizedBox(height: 26),
          Text(t.bills, style: text.titleMedium),
          const SizedBox(height: 6),
          for (final b in plan.bills)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: [
                  Icon(
                    b.paid ? Icons.check_circle : Icons.error_outline,
                    size: 20,
                    color: b.paid ? Palette.leaf : Palette.berry,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${dayLabel(context, b.at)}, ${b.paid ? t.billPaid : t.billFailed}',
                      style: text.bodyLarge,
                    ),
                  ),
                  Text(context.price(b.amount), style: Type.ui(16, weight: 560, color: Palette.ink, digits: true)),
                ],
              ),
            ),
        ],
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(onPressed: idle ? _cancel : null, child: Text(t.planCancel)),
        ),
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary(this.plan);
  final Plan plan;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final (status, color) = switch (plan.status) {
      PlanStatus.active => (t.planActive, Palette.leaf),
      PlanStatus.pastDue => (t.planPastDue, Palette.berry),
      PlanStatus.paused => (t.planPaused, Palette.honey),
      PlanStatus.canceled => (t.planCanceled, Palette.inkDim),
      PlanStatus.incomplete => (t.planIncomplete, Palette.honey),
    };
    final name = switch (plan.size) {
      PlanSize.s => t.planS,
      PlanSize.m => t.planM,
      PlanSize.l => t.planL,
    };
    final rhythm = switch (plan.everyWeeks) {
      1 => t.every1,
      2 => t.every2,
      _ => t.every4,
    };
    Widget fact(String label, String value, {bool strong = false}) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Type.ui(13.5, color: Palette.inkDim)),
          const SizedBox(height: 1),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            layoutBuilder: (current, previous) => Stack(children: [...previous, ?current]),
            child: Text(
              value,
              key: ValueKey(value),
              style: strong ? Type.display(24, color: Palette.ink) : Type.ui(16, weight: 560, color: Palette.ink),
            ),
          ),
        ],
      ),
    );
    final next = plan.nextChargeAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.circle, size: 10, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(status, style: Type.ui(15.5, weight: 620, color: color)),
            ),
          ],
        ),
        if (next != null && plan.status == PlanStatus.active)
          fact(t.planNext, plan.busy ? t.planBusy : dayLabel(context, next, weekday: true), strong: true),
        fact('$name, ${t.planStems(plan.size.stems)}', '$rhythm, ${t.planPrice(context.price(plan.price))}'),
        if (plan.card case final card?) fact(t.planCard, _cardName(card)),
      ],
    );
  }

  static String _cardName(String label) {
    final parts = label.split(' ');
    final brand = parts.first;
    return '${brand[0].toUpperCase()}${brand.substring(1)} •••• ${parts.last}';
  }
}

/// The card has failed, but nobody loses their flowers over it.
class _Grace extends StatelessWidget {
  const _Grace({required this.plan, required this.onPay});
  final Plan plan;
  final VoidCallback? onPay;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final sum = context.price(plan.overdue ?? plan.price);
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: const Color(0xFFFBE9EE), borderRadius: BorderRadius.circular(20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t.graceTitle, style: Type.display(21, color: Palette.ink)),
          const SizedBox(height: 8),
          Text(t.graceBody(sum), style: Theme.of(context).textTheme.bodyLarge),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: onPay,
            child: Text(t.gracePay(sum), textAlign: TextAlign.center),
          ),
        ],
      ),
    );
  }
}

class _TimeMachine extends StatelessWidget {
  const _TimeMachine({required this.plan, required this.simulated, required this.onJump, required this.onBreak});
  final Plan plan;
  final bool simulated;
  final VoidCallback? onJump;
  final VoidCallback? onBreak;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return OnStage(
      child: Builder(
        builder: (context) => Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(gradient: stageLight, borderRadius: BorderRadius.circular(22)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.science_outlined, size: 22, color: Palette.honeyLight),
                  const SizedBox(width: 8),
                  Expanded(child: Text(t.planLabTitle, style: Theme.of(context).textTheme.titleLarge)),
                ],
              ),
              const SizedBox(height: 6),
              Text(simulated ? t.planLabSim : t.planLabBody, style: Type.ui(14.5, color: Palette.onStageDim)),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: onJump,
                style: FilledButton.styleFrom(
                  backgroundColor: Palette.honeyLight,
                  foregroundColor: Palette.stage,
                  disabledBackgroundColor: Palette.stageLine,
                  disabledForegroundColor: Palette.onStageDim,
                ),
                child: Text(plan.busy ? t.planBusy : t.planJump),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: onBreak,
                child: Text(plan.cardWillFail ? t.planCardBroken : t.planBreakCard, textAlign: TextAlign.center),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
