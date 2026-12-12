import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../shared/texts.dart';
import 'theme.dart';

/// Bottom navigation. The first tab is the stage, so the bar is dark there and light elsewhere.
class Shell extends StatelessWidget {
  const Shell({super.key, required this.tabs});
  final StatefulNavigationShell tabs;

  @override
  Widget build(BuildContext context) {
    final dark = tabs.currentIndex == 0;
    final ink = dark ? Palette.onStage : Palette.ink;
    final dim = dark ? Palette.onStageDim : Palette.inkDim;
    final t = context.t;
    final items = [
      (Icons.local_florist_outlined, Icons.local_florist, t.navBouquet),
      (Icons.autorenew, Icons.autorenew, t.navWeekly),
      (Icons.event_seat_outlined, Icons.event_seat, t.navClasses),
      (Icons.receipt_long_outlined, Icons.receipt_long, t.navOrders),
    ];
    final page = Scaffold(
      backgroundColor: dark ? Palette.stage : Palette.paper,
      body: tabs,
      bottomNavigationBar: Material(
        color: dark ? Palette.stage : Palette.card,
        child: SafeArea(
          top: false,
          child: Container(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: dark ? Palette.stageLine : Palette.line)),
            ),
            child: Row(
              children: [
                for (final (i, (icon, filled, label)) in items.indexed)
                  Expanded(
                    child: Semantics(
                      selected: i == tabs.currentIndex,
                      button: true,
                      child: InkResponse(
                        onTap: () => tabs.goBranch(i, initialLocation: i == tabs.currentIndex),
                        highlightShape: BoxShape.rectangle,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                i == tabs.currentIndex ? filled : icon,
                                size: 24,
                                color: i == tabs.currentIndex ? ink : dim,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Type.ui(
                                  12.5,
                                  weight: i == tabs.currentIndex ? 650 : 500,
                                  color: i == tabs.currentIndex ? ink : dim,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    return dark ? StatusBar.onStage(child: page) : StatusBar.onPaper(child: page);
  }
}
