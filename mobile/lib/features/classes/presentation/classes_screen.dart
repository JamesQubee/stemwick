import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../app/top_bar.dart';
import '../../../shared/texts.dart';
import '../../../shared/trouble.dart';
import '../../bouquet/application/bouquet_controller.dart';
import '../application/classes_controller.dart';
import '../domain/flower_class.dart';
import 'round_table.dart';

class ClassesScreen extends ConsumerWidget {
  const ClassesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final text = Theme.of(context).textTheme;
    final sessions = ref.watch(sessionsProvider);
    final classes = <String, List<ClassSession>>{};
    for (final s in sessions.value ?? const <ClassSession>[]) {
      (classes[s.item] ??= []).add(s);
    }
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const TopBar(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                children: [
                  Text(t.classesTitle, style: text.headlineMedium),
                  const SizedBox(height: 6),
                  Text(t.classesBody, style: text.bodyLarge!.copyWith(color: Palette.inkDim)),
                  const SizedBox(height: 18),
                  if (!sessions.hasValue && sessions.hasError)
                    Trouble(onRetry: () => ref.invalidate(sessionsProvider))
                  else if (!sessions.hasValue)
                    const SizedBox(height: 200, child: Center(child: CircularProgressIndicator())),
                  for (final MapEntry(key: item, value: dates) in classes.entries) ...[
                    _ClassCard(item: item, dates: dates),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String aboutClass(BuildContext context, String item) => switch (item) {
  'class:spring' => context.t.classAboutSpring,
  'class:table' => context.t.classAboutTable,
  _ => context.t.classAboutWreath,
};

class _ClassCard extends ConsumerWidget {
  const _ClassCard({required this.item, required this.dates});
  final String item;
  final List<ClassSession> dates;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final region = ref.watch(regionProvider);
    final price = ref.watch(classInfosProvider).value?[item]?.priceIn(region);
    return OnStage(
      child: Container(
        decoration: BoxDecoration(gradient: stageLight, borderRadius: BorderRadius.circular(24)),
        padding: const EdgeInsets.fromLTRB(18, 18, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.item(item), style: Type.display(22, color: Palette.onStage)),
                      const SizedBox(height: 6),
                      Text(aboutClass(context, item), style: Type.ui(14.5, color: Palette.onStageDim)),
                      const SizedBox(height: 8),
                      if (price != null)
                        Text(
                          context.price(price),
                          style: Type.ui(17, weight: 620, color: Palette.onStage, digits: true),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox.square(dimension: 112, child: RoundTable(session: dates.first)),
              ],
            ),
            const SizedBox(height: 12),
            for (final s in dates) _DateRow(s),
          ],
        ),
      ),
    );
  }
}

class _DateRow extends StatelessWidget {
  const _DateRow(this.session);
  final ClassSession session;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final booked = session.booked;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.push('/classes/${session.id}'),
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: Palette.stageLine)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${dayLabel(context, session.startsAt)}, ${timeLabel(context, session.startsAt)}',
                  style: Type.ui(16, weight: 560, color: Palette.onStage, digits: true),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                booked == null ? t.seatsLeft(session.free) : t.bookedSeat(booked.number),
                style: Type.ui(14.5, color: booked == null ? Palette.onStageDim : Palette.berryLight),
              ),
              const Icon(Icons.chevron_right, color: Palette.onStageDim),
            ],
          ),
        ),
      ),
    );
  }
}
