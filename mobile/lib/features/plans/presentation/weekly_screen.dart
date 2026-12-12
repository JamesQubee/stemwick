import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/top_bar.dart';
import '../../../shared/sheet_page.dart';
import '../../../shared/texts.dart';
import '../../../shared/trouble.dart';
import '../../bouquet/domain/bouquet.dart';
import '../../bouquet/presentation/bouquet_stage.dart';
import '../../bouquet/presentation/flower_engine/scene.dart';
import '../../orders/domain/order.dart' show PlanSize;
import '../application/plans_controller.dart';
import '../domain/plan.dart';
import 'new_plan.dart';
import 'running_plan.dart';

/// Flowers every week: the offer, or the plan that is running.
class WeeklyScreen extends ConsumerStatefulWidget {
  const WeeklyScreen({super.key});

  @override
  ConsumerState<WeeklyScreen> createState() => _WeeklyScreenState();
}

class _WeeklyScreenState extends ConsumerState<WeeklyScreen> {
  PlanSize? _shown;
  Bouquet _bouquet = const Bouquet();

  /// Another size swaps the flowers but not the vase, so old stems leave and new ones grow.
  Bouquet _bouquetFor(PlanSize size) {
    if (_shown == size) return _bouquet;
    _bouquet = _shown == null ? Bouquet.of(size.sample) : _bouquet.replaceWith(size.sample);
    _shown = size;
    return _bouquet;
  }

  @override
  Widget build(BuildContext context) {
    final loaded = ref.watch(currentPlanProvider);
    final draft = ref.watch(planProvider);
    final plan = loaded.value;
    final size = plan?.size ?? draft.size;
    // "No plan" may be old news right after subscribing, so it is not shown while a newer answer is on its way.
    final waiting = !loaded.hasValue || (plan == null && loaded.isLoading);
    return SheetPage(
      top: const TopBar(),
      stageShare: .42,
      stage: BouquetStage(
        stems: _bouquetFor(size).stems,
        settled: true,
        mood: switch (plan?.status) {
          PlanStatus.pastDue => BouquetMood.hurt,
          PlanStatus.active when plan!.busy => BouquetMood.breathing,
          _ => BouquetMood.calm,
        },
        semanticLabel: context.t.planStems(size.stems),
      ),
      footer: waiting || plan != null ? null : const SubscribeButton(),
      children: [
        if (loaded.hasError && waiting)
          Trouble(onRetry: () => ref.invalidate(currentPlanProvider))
        else if (waiting)
          const SizedBox(height: 160, child: Center(child: CircularProgressIndicator()))
        else if (plan == null)
          const NewPlan()
        else
          RunningPlan(plan),
      ],
    );
  }
}
