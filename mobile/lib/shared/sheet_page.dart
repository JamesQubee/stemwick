import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import 'texts.dart';

/// The flowers stay on stage above, paper slides over the lower part.
class SheetPage extends StatelessWidget {
  const SheetPage({
    super.key,
    this.title = '',
    this.top,
    required this.stage,
    required this.children,
    this.stageShare = .42,
    this.footer,
  });

  final String title;

  /// Replaces the back arrow and the title, for pages that are tabs.
  final Widget? top;
  final Widget stage;

  /// Height of the stage as a share of the page; changes are animated.
  final double stageShare;
  final List<Widget> children;
  final Widget? footer;

  static const _overlap = 22.0;
  static const _slide = Duration(milliseconds: 520);

  @override
  Widget build(BuildContext context) => StatusBar.onStage(
    child: Scaffold(
      backgroundColor: Palette.stage,
      body: LayoutBuilder(
        builder: (context, box) {
          final edge = (box.maxHeight * stageShare).clamp(190.0, 520.0);
          final safe = MediaQuery.paddingOf(context).top;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: _slide,
                curve: Curves.easeOutCubic,
                top: 0,
                left: 0,
                right: 0,
                height: edge + _overlap,
                child: DecoratedBox(
                  decoration: const BoxDecoration(gradient: stageLight),
                  child: OnStage(
                    child: Padding(
                      // Below the name of the shop on tabs; a back arrow leaves the middle free.
                      padding: EdgeInsets.only(top: safe + (top == null ? 10 : 46), bottom: _overlap + 4),
                      child: stage,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: safe,
                child: OnStage(child: top ?? _BackRow(title)),
              ),
              AnimatedPositioned(
                duration: _slide,
                curve: Curves.easeOutCubic,
                top: edge,
                left: 0,
                right: 0,
                bottom: 0,
                child: _Paper(footer: footer, children: children),
              ),
            ],
          );
        },
      ),
    ),
  );
}

class _BackRow extends StatelessWidget {
  const _BackRow(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(6, 6, 16, 0),
    child: Row(
      children: [
        IconButton(
          tooltip: context.t.back,
          onPressed: () => context.canPop() ? context.pop() : context.go('/'),
          icon: const Icon(Icons.arrow_back, color: Palette.onStage),
        ),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Type.ui(17, weight: 600, color: Palette.onStage),
          ),
        ),
      ],
    ),
  );
}

class _Paper extends StatelessWidget {
  const _Paper({required this.children, required this.footer});
  final List<Widget> children;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      color: Palette.paper,
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        Expanded(
          // Not lazy: sheets are short, and every part of them has to be findable by a screen reader.
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 24, 20, footer == null ? 28 : 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
          ),
        ),
        if (footer != null)
          DecoratedBox(
            decoration: const BoxDecoration(
              color: Palette.paper,
              border: Border(top: BorderSide(color: Palette.line)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                child: SizedBox(width: double.infinity, child: footer),
              ),
            ),
          ),
      ],
    ),
  );
}
