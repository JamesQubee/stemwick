import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../shared/texts.dart';
import 'frame.dart';
import 'locale.dart';
import 'services.dart';
import 'theme.dart';

/// Name of the shop, language, the way to the payment lab.
class TopBar extends ConsumerWidget {
  const TopBar({super.key, this.title = 'Stemwick', this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lab = ref.watch(configProvider).value?.lab ?? false;
    final beside = LabBeside.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 10, 6),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                child: Text(title, style: Type.display(25, color: Theme.of(context).colorScheme.onSurface)),
              ),
            ),
          ),
          ?trailing,
          TextButton(
            onPressed: () => ref.read(localeProvider.notifier).toggle(),
            child: Semantics(
              label: context.t.language,
              excludeSemantics: true,
              child: Text(context.lang == 'ru' ? 'EN' : 'RU'),
            ),
          ),
          if (lab && !beside)
            IconButton(
              tooltip: context.t.lab,
              onPressed: () => context.push('/lab'),
              color: Theme.of(context).colorScheme.onSurface,
              icon: const Icon(Icons.science_outlined),
            ),
        ],
      ),
    );
  }
}
