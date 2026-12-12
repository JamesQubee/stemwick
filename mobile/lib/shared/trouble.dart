import 'package:material_ui/material_ui.dart';

import 'texts.dart';

/// Something could not be loaded: says so and offers to try again.
class Trouble extends StatelessWidget {
  const Trouble({super.key, required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(context.t.offlineTitle, style: text.titleLarge, textAlign: TextAlign.center),
        const SizedBox(height: 6),
        Text(context.t.offlineBody, style: text.bodyMedium, textAlign: TextAlign.center),
        const SizedBox(height: 14),
        OutlinedButton(onPressed: onRetry, child: Text(context.t.retry)),
      ],
    );
  }
}
