import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'texts.dart';

/// "Valid for 9:05", counted down every second.
class CountdownText extends StatefulWidget {
  const CountdownText({super.key, required this.until, required this.say, this.style, this.textAlign, this.onEnd});

  final DateTime until;
  final String Function(String left) say;
  final TextStyle? style;
  final TextAlign? textAlign;
  final VoidCallback? onEnd;

  @override
  State<CountdownText> createState() => _CountdownTextState();
}

class _CountdownTextState extends State<CountdownText> {
  Timer? _tick;
  bool _ended = false;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
  }

  void _onTick() {
    setState(() {});
    if (_ended || widget.until.isAfter(DateTime.now())) return;
    _ended = true;
    widget.onEnd?.call();
  }

  @override
  void didUpdateWidget(CountdownText old) {
    super.didUpdateWidget(old);
    if (old.until != widget.until) _ended = false;
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text(
    widget.say(countdown(widget.until.difference(DateTime.now()))),
    textAlign: widget.textAlign,
    style: widget.style,
  );
}
