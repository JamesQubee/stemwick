import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/money.dart';
import '../../../core/region.dart';
import '../../../shared/texts.dart';
import '../application/bouquet_controller.dart';

const _signs = {Region.eu: '€', Region.us: r'$', Region.ru: '₽', Region.vn: 'đ'};

/// "Europe · €": where the customer pays from.
class RegionButton extends ConsumerWidget {
  const RegionButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final region = ref.watch(regionProvider);
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 44),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        shape: const StadiumBorder(),
      ),
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Palette.paper,
        builder: (_) => const _RegionSheet(),
      ),
      child: Text('${context.t.region(region)} · ${_signs[region]}'),
    );
  }
}

class _RegionSheet extends ConsumerWidget {
  const _RegionSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chosen = ref.watch(regionProvider);
    final prices = ref.watch(priceListProvider).value;
    final bouquet = ref.watch(bouquetProvider);
    final text = Theme.of(context).textTheme;
    return Theme(
      data: buildTheme(Brightness.light),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.t.regionTitle, style: Type.display(23, color: Palette.ink)),
              const SizedBox(height: 4),
              Text(context.t.regionHint, style: text.bodyMedium!.copyWith(color: Palette.inkDim)),
              const SizedBox(height: 12),
              for (final r in Region.values)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  title: Text(context.t.region(r), style: Type.ui(17, weight: 600, color: Palette.ink)),
                  subtitle: Text(_methods[r]!, style: Type.ui(14, color: Palette.inkDim)),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (prices != null && !bouquet.isEmpty)
                        Text(
                          context.price(prices.totalOf(bouquet, r)),
                          style: Type.ui(16, weight: 600, color: Palette.ink, digits: true),
                        )
                      else
                        Text(_signs[r]!, style: Type.ui(16, color: Palette.ink)),
                      const SizedBox(width: 10),
                      Icon(
                        r == chosen ? Icons.check_circle : Icons.circle_outlined,
                        color: r == chosen ? Palette.berry : Palette.line,
                      ),
                    ],
                  ),
                  onTap: () {
                    ref.read(regionProvider.notifier).choose(r);
                    Navigator.pop(context);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  static const _methods = {
    Region.eu: 'Visa, Mastercard, Apple Pay, Google Pay, iDEAL, Bancontact, Klarna',
    Region.us: 'Visa, Mastercard, Apple Pay, Google Pay, Klarna',
    Region.ru: 'СБП',
    Region.vn: 'VietQR',
  };
}

/// Shown next to sums while prices are loading.
String priceOrDash(BuildContext context, Money? money) => money == null ? '···' : context.price(money);
