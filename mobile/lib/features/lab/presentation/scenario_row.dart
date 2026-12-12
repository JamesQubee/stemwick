import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../l10n/strings.dart';
import '../../../shared/texts.dart';
import '../domain/lab.dart';

/// One accident: what happens, how far it is, how it ended.
class ScenarioRow extends StatefulWidget {
  const ScenarioRow({
    super.key,
    required this.scenario,
    required this.run,
    required this.playing,
    required this.onPlay,
  });

  final Scenario scenario;
  final Run? run;
  final bool playing;
  final VoidCallback? onPlay;

  @override
  State<ScenarioRow> createState() => _ScenarioRowState();
}

class _ScenarioRowState extends State<ScenarioRow> {
  @override
  void didUpdateWidget(ScenarioRow old) {
    super.didUpdateWidget(old);
    if (!widget.playing || old.playing) return;
    // "Play all" walks down the list: keep the one that is playing in sight.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        Scrollable.ensureVisible(
          context,
          alignment: .35,
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeInOutCubic,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final ScenarioRow(:scenario, :run, :playing, :onPlay) = widget;
    final (title, body) = t.scenario(scenario);
    final passed = playing ? null : run?.passed;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Palette.stageLine)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: SizedBox.square(
              dimension: 22,
              child: playing
                  ? const CircularProgressIndicator(strokeWidth: 2.5, color: Palette.honeyLight)
                  : switch (passed) {
                      true => Icon(Icons.check_circle, size: 22, color: Palette.leafLight, semanticLabel: t.labPassed),
                      false => Icon(Icons.cancel, size: 22, color: Palette.berryLight, semanticLabel: t.labFailed),
                      null => const Icon(Icons.circle_outlined, size: 22, color: Palette.stageLine),
                    },
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Type.ui(15.5, weight: 600, color: playing ? Palette.honeyLight : Palette.onStage)),
                const SizedBox(height: 1),
                Text(body, style: Type.ui(14, color: Palette.onStageDim)),
                if (playing && run != null) ...[const SizedBox(height: 8), _Steps(done: run.step, all: run.steps)],
              ],
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: '${t.labPlay}: $title',
            onPressed: onPlay,
            color: Palette.onStage,
            disabledColor: Palette.stageLine,
            icon: const Icon(Icons.play_arrow_rounded, size: 28),
          ),
        ],
      ),
    );
  }
}

class _Steps extends StatelessWidget {
  const _Steps({required this.done, required this.all});
  final int done;
  final int all;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 0; i < all; i++)
        Expanded(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            height: 5,
            margin: EdgeInsets.only(right: i == all - 1 ? 0 : 4),
            decoration: BoxDecoration(
              color: i < done ? Palette.honeyLight : Palette.stageLine,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
    ],
  );
}

extension ScenarioNames on Strings {
  (String, String) scenario(Scenario s) => switch (s) {
    Scenario.lostAnswer => (scLostAnswer, scLostAnswerD),
    Scenario.threeDs => (scThreeDs, scThreeDsD),
    Scenario.declined => (scDeclined, scDeclinedD),
    Scenario.killed => (scKilled, scKilledD),
    Scenario.lateWebhook => (scLate, scLateD),
    Scenario.storm => (scStorm, scStormD),
    Scenario.price => (scPrice, scPriceD),
    Scenario.lastSeat => (scSeat, scSeatD),
    Scenario.renewal => (scRenewal, scRenewalD),
    Scenario.expired => (scExpired, scExpiredD),
    Scenario.partial => (scPartial, scPartialD),
  };
}
