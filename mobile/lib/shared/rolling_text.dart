import 'package:material_ui/material_ui.dart';

/// A sum whose digits roll like a counter when it changes. Reads as plain text for screen readers.
class RollingText extends StatelessWidget {
  const RollingText(this.text, {super.key, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    if (still) return Text(text, style: style);
    return Semantics(
      label: text,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Keyed from the right, so that the cents stay the cents when the sum gets longer.
          for (var i = 0; i < text.length; i++) _Glyph(text[i], key: ValueKey(text.length - i), style: style),
        ],
      ),
    );
  }
}

class _Glyph extends StatelessWidget {
  const _Glyph(this.char, {super.key, required this.style});
  final String char;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final digit = int.tryParse(char);
    if (digit == null) return Text(char, style: style);
    final size = (TextPainter(
      text: TextSpan(text: '0', style: style),
      textDirection: TextDirection.ltr,
    )..layout()).size;
    return ClipRect(
      child: SizedBox(
        width: size.width,
        height: size.height,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: digit.toDouble(), end: digit.toDouble()),
          duration: const Duration(milliseconds: 480),
          curve: Curves.easeOutCubic,
          builder: (_, value, _) => OverflowBox(
            alignment: Alignment.topCenter,
            maxHeight: double.infinity,
            child: Transform.translate(
              offset: Offset(0, -value * size.height),
              child: Column(children: [for (var d = 0; d < 10; d++) Text('$d', style: style)]),
            ),
          ),
        ),
      ),
    );
  }
}
