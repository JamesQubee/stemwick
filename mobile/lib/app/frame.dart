import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// True when the payment lab stands next to the app and needs no button of its own.
class LabBeside extends InheritedWidget {
  const LabBeside({super.key, required this.beside, required super.child});
  final bool beside;

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<LabBeside>()?.beside ?? false;

  @override
  bool updateShouldNotify(LabBeside old) => old.beside != beside;
}

/// On a phone the app fills the screen. On a desk it keeps the shape of a phone, and the payment lab
/// stands beside it.
class Frame extends StatelessWidget {
  const Frame({super.key, required this.app, required this.lab});

  final Widget app;
  final Widget? lab;

  static const wide = 900.0;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final size = media.size;
    if (size.width < wide) {
      // Tablets and narrow windows: one column that stays readable.
      if (size.width <= 560) return LabBeside(beside: false, child: app);
      return LabBeside(
        beside: false,
        child: ColoredBox(
          color: Palette.stage,
          child: Center(
            child: _Phone(size: Size(480, size.height), media: media, radius: 0, child: app),
          ),
        ),
      );
    }
    final height = (size.height - 48).clamp(480.0, 880.0);
    final phone = Size((height * .485).clamp(360.0, 420.0), height);
    return LabBeside(
      beside: lab != null,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-.5, -.3),
            radius: 1.2,
            colors: [Color(0xFF1D2A23), Color(0xFF0D1310)],
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(width: size.width < 1200 ? 24 : 56),
            _Phone(size: phone, media: media, radius: 34, child: app),
            if (lab != null) ...[
              SizedBox(width: size.width < 1200 ? 28 : 56),
              Flexible(
                child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: lab),
              ),
              SizedBox(width: size.width < 1200 ? 24 : 56),
            ],
          ],
        ),
      ),
    );
  }
}

class _Phone extends StatelessWidget {
  const _Phone({required this.size, required this.media, required this.radius, required this.child});
  final Size size;
  final MediaQueryData media;
  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(radius + 2),
      border: radius == 0 ? null : Border.all(color: const Color(0xFF3C4B42), width: 2),
    ),
    child: Padding(
      padding: EdgeInsets.all(radius == 0 ? 0 : 2),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: SizedBox.fromSize(
          size: size,
          child: MediaQuery(
            data: media.copyWith(size: size, padding: EdgeInsets.zero),
            child: child,
          ),
        ),
      ),
    ),
  );
}
