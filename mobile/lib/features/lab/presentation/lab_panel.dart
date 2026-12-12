import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/frame.dart';
import '../../../app/theme.dart';
import '../../../shared/rolling_text.dart';
import '../../../shared/texts.dart';
import '../../orders/domain/event.dart';
import '../../orders/presentation/event_line.dart';
import '../application/lab_controller.dart';
import '../domain/lab.dart';
import 'money_count.dart';
import 'scenario_row.dart';

/// Where payments are broken on purpose. Stands beside the phone on a desk; on a phone it is a page.
class LabPanel extends ConsumerWidget {
  const LabPanel({super.key, this.onShow});

  /// Takes the phone beside the panel to the order that is being played with.
  final ValueChanged<String>? onShow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (onShow != null) {
      ref.listen(labProvider.select((s) => _placeOf(s.current)), (_, place) {
        if (place != null) onShow!(place);
      });
    }
    return OnStage(
      child: Material(
        type: MaterialType.transparency,
        child: LayoutBuilder(
          builder: (context, box) => box.maxWidth >= 600
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Head(),
                      SizedBox(height: 20),
                      MoneyCount(),
                      SizedBox(height: 22),
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(flex: 11, child: SingleChildScrollView(child: _Accidents())),
                            SizedBox(width: 28),
                            Expanded(flex: 10, child: SingleChildScrollView(child: _Watch())),
                          ],
                        ),
                      ),
                    ],
                  ),
                )
              : const SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(20, 8, 20, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Head(),
                      SizedBox(height: 20),
                      MoneyCount(),
                      SizedBox(height: 24),
                      _Accidents(),
                      SizedBox(height: 28),
                      _Watch(),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  static String? _placeOf(Run? run) {
    if (run == null || run.orderId == null) return null;
    // A renewal is watched on the subscription page, but the first payment on its order.
    if (run.planId != null && run.step >= 2) return '/weekly';
    return '/orders/${run.orderId}';
  }
}

class _Head extends StatelessWidget {
  const _Head();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(context.t.labTitle, style: Type.display(30, color: Palette.onStage)),
      const SizedBox(height: 6),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Text(context.t.labIntro, style: Type.ui(16, color: Palette.onStageDim)),
      ),
    ],
  );
}

class _Accidents extends ConsumerWidget {
  const _Accidents();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final state = ref.watch(labProvider);
    final idle = state.playing == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(t.labScenarios, style: Theme.of(context).textTheme.titleLarge)),
            FilledButton(
              onPressed: idle ? () => unawaited(ref.read(labProvider.notifier).playAll()) : null,
              style: FilledButton.styleFrom(
                minimumSize: const Size(48, 44),
                padding: const EdgeInsets.symmetric(horizontal: 18),
                backgroundColor: Palette.honeyLight,
                foregroundColor: Palette.stage,
                disabledBackgroundColor: Palette.stageLine,
                disabledForegroundColor: Palette.onStageDim,
              ),
              child: Text(state.queue == 0 ? t.labPlayAll : t.labPlaying(state.queue, Scenario.values.length)),
            ),
          ],
        ),
        if (state.trouble) ...[
          const SizedBox(height: 10),
          Text(t.offlineBody, style: Type.ui(14.5, weight: 550, color: Palette.berryLight)),
        ],
        const SizedBox(height: 10),
        for (final s in Scenario.values)
          ScenarioRow(
            scenario: s,
            run: state.runs[s],
            playing: state.playing == s,
            onPlay: idle ? () => unawaited(ref.read(labProvider.notifier).play(s)) : null,
          ),
      ],
    );
  }
}

/// Faults for the visitor's own payment, and everything the server notices.
class _Watch extends ConsumerWidget {
  const _Watch();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final text = Theme.of(context).textTheme;
    final armed = ref.watch(labProvider.select((s) => s.armed));
    final busy = ref.watch(labProvider.select((s) => s.playing != null));
    final events = ref.watch(feedProvider).value ?? const <PaymentEvent>[];
    final newest = events.reversed.take(40).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t.labFaults, style: text.titleLarge),
        const SizedBox(height: 10),
        for (final f in Fault.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _FaultButton(
              label: switch (f) {
                Fault.dropAnswer => t.faultDrop,
                Fault.delayWebhook => t.faultDelay,
                Fault.repeatWebhook => t.faultRepeat,
                Fault.loseWebhook => t.faultLose,
              },
              armed: armed == f,
              onTap: busy ? null : () => unawaited(ref.read(labProvider.notifier).arm(f).catchError((_) {})),
            ),
          ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          alignment: Alignment.topLeft,
          child: armed == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(t.faultArmed, style: Type.ui(14.5, weight: 600, color: Palette.berryLight)),
                ),
        ),
        const SizedBox(height: 20),
        Text(t.labFeed, style: text.titleLarge),
        const SizedBox(height: 6),
        if (newest.isEmpty)
          Text(t.labFeedEmpty, style: Type.ui(15, color: Palette.onStageDim))
        else
          for (final (i, e) in newest.indexed)
            _Grow(
              key: ValueKey(e.id),
              child: EventLine(e, first: i == 0, last: i == newest.length - 1, showOrder: true),
            ),
      ],
    );
  }
}

class _FaultButton extends StatelessWidget {
  const _FaultButton({required this.label, required this.armed, required this.onTap});
  final String label;
  final bool armed;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    toggled: armed,
    child: Material(
      color: armed ? const Color(0xFF4A1F2E) : Palette.stageRaised,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: armed ? Palette.berryLight : Palette.stageLine, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(
                armed ? Icons.flash_on : Icons.flash_on_outlined,
                size: 20,
                color: armed ? Palette.berryLight : Palette.onStageDim,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(label, style: Type.ui(15, weight: 560, color: Palette.onStage)),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// A new line pushes the others down instead of jumping in.
class _Grow extends StatelessWidget {
  const _Grow({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery.disableAnimationsOf(context)
      ? child
      : TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 340),
          curve: Curves.easeOutCubic,
          builder: (_, v, child) => ClipRect(
            child: Align(
              alignment: Alignment.bottomLeft,
              heightFactor: v,
              child: Opacity(opacity: v, child: child),
            ),
          ),
          child: child,
        );
}

/// The lab as a page of its own, for screens without room beside the app.
/// The lab as a page of its own. Its address can be sent to somebody: on a wide screen it leads to the
/// shop, because the panel already stands beside it.
class LabScreen extends StatefulWidget {
  const LabScreen({super.key});

  @override
  State<LabScreen> createState() => _LabScreenState();
}

class _LabScreenState extends State<LabScreen> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!LabBeside.of(context)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _leave();
    });
  }

  void _leave() => context.canPop() ? context.pop() : context.go('/');

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Palette.stage,
    appBar: AppBar(
      leading: BackButton(onPressed: _leave),
      systemOverlayStyle: SystemUiOverlayStyle.light,
      backgroundColor: Palette.stage,
      surfaceTintColor: Colors.transparent,
      foregroundColor: Palette.onStage,
    ),
    body: const SafeArea(top: false, child: LabPanel()),
  );
}

/// Big figure with its name, used by [MoneyCount].
class Figure extends StatelessWidget {
  const Figure({super.key, required this.value, required this.label, required this.color});
  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: RollingText(value, style: Type.ui(46, weight: 640, color: color, digits: true, height: 1.1)),
      ),
      Text(label, style: Type.ui(14.5, color: Palette.onStageDim)),
    ],
  );
}
