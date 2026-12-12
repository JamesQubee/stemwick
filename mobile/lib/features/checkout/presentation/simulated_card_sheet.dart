import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:payflow/payflow.dart';

import '../../../app/theme.dart';
import '../../../core/money.dart';
import '../../../shared/texts.dart';
import '../application/payment_controller.dart';

/// Takes the place of Stripe's window when the server runs without a key.
Future<WindowResult> showSimulatedCard(GlobalKey<NavigatorState> navigator, Payment payment) async {
  final context = navigator.currentContext;
  if (context == null || !context.mounted) return WindowResult.dismissed;
  final done = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Palette.paper,
    builder: (_) => _SimulatedCardSheet(payment),
  );
  return done ?? false ? WindowResult.done : WindowResult.dismissed;
}

class _SimulatedCardSheet extends ConsumerStatefulWidget {
  const _SimulatedCardSheet(this.payment);
  final Payment payment;

  @override
  ConsumerState<_SimulatedCardSheet> createState() => _SimulatedCardSheetState();
}

class _SimulatedCardSheetState extends ConsumerState<_SimulatedCardSheet> {
  bool _asking = false;
  bool _busy = false;
  bool _failed = false;

  Future<void> _answer(String card) async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await ref.read(methodsRepositoryProvider).answerCard(widget.payment.id, card);
      if (!mounted) return;
      if (card == 'challenge') {
        setState(() => _asking = true);
      } else {
        Navigator.pop(context, true);
      }
    } on Exception {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final text = Theme.of(context).textTheme;
    final price = context.price(Money(widget.payment.amount, widget.payment.currency));
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Card(price: price, asking: _asking),
            const SizedBox(height: 18),
            Text(_asking ? t.secureTitle : t.simTitle, style: text.titleLarge),
            const SizedBox(height: 4),
            Text(_asking ? t.simCode : t.simBody, style: text.bodyMedium!.copyWith(color: Palette.inkDim)),
            if (_failed) ...[
              const SizedBox(height: 10),
              Text(t.offlineBody, style: Type.ui(15, weight: 550, color: Palette.berry)),
            ],
            const SizedBox(height: 16),
            if (_asking)
              FilledButton(onPressed: _busy ? null : () => _answer('good'), child: Text(t.simConfirm))
            else ...[
              FilledButton(onPressed: _busy ? null : () => _answer('good'), child: Text(t.simGood)),
              const SizedBox(height: 10),
              OutlinedButton(onPressed: _busy ? null : () => _answer('challenge'), child: Text(t.simChallenge)),
              const SizedBox(height: 10),
              OutlinedButton(onPressed: _busy ? null : () => _answer('declined'), child: Text(t.simDeclined)),
            ],
          ],
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.price, required this.asking});
  final String price;
  final bool asking;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1.9,
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2B4437), Palette.stage],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Stemwick', style: Type.display(19, color: Palette.onStage)),
                ),
                Text(context.t.tagSimulator, style: Type.ui(14, color: Palette.onStageDim)),
              ],
            ),
            const Spacer(),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: Text(
                asking ? '1  2  3  4' : '4242  4242  4242  4242',
                key: ValueKey(asking),
                style: Type.ui(20, weight: 550, color: Palette.onStage, digits: true),
              ),
            ),
            const SizedBox(height: 10),
            Text(price, style: Type.ui(16, weight: 600, color: Palette.onStageDim, digits: true)),
          ],
        ),
      ),
    ),
  );
}
