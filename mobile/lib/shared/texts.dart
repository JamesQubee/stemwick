import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import '../core/money.dart';
import '../core/region.dart';
import '../features/bouquet/domain/bouquet.dart';
import '../features/checkout/domain/delivery.dart';
import '../l10n/strings.dart';

extension Texts on BuildContext {
  Strings get t => Strings.of(this);
  String get lang => Localizations.localeOf(this).languageCode;
  String price(Money m) => m.format(lang);
}

extension Names on Strings {
  String region(Region r) => switch (r) {
    Region.eu => regionEu,
    Region.us => regionUs,
    Region.ru => regionRu,
    Region.vn => regionVn,
  };

  String stem(StemKind k) => switch (k) {
    StemKind.peony => stemPeony,
    StemKind.tulip => stemTulip,
    StemKind.anemone => stemAnemone,
    StemKind.chamomile => stemChamomile,
    StemKind.lavender => stemLavender,
    StemKind.eucalyptus => stemEucalyptus,
  };

  String preset(Preset p) => switch (p) {
    Preset.garden => presetGarden,
    Preset.noon => presetNoon,
    Preset.dusk => presetDusk,
    Preset.meadow => presetMeadow,
  };

  String paper(WrapPaper p) => switch (p) {
    WrapPaper.kraft => paperKraft,
    WrapPaper.ivory => paperIvory,
    WrapPaper.sage => paperSage,
    WrapPaper.night => paperNight,
  };

  String ribbon(Ribbon r) => switch (r) {
    Ribbon.raspberry => ribbonRaspberry,
    Ribbon.honey => ribbonHoney,
    Ribbon.iris => ribbonIris,
    Ribbon.linen => ribbonLinen,
  };

  /// Name of an order line as the server writes it.
  String item(String id) {
    final stemKind = StemKind.ofItem(id);
    if (stemKind != null) return stem(stemKind);
    return switch (id) {
      'extra:wrap' => lineWrap,
      'extra:delivery' => lineDelivery,
      'plan:s' => linePlanS,
      'plan:m' => linePlanM,
      'plan:l' => linePlanL,
      'class:spring' => classSpring,
      'class:table' => classTable,
      'class:wreath' => classWreath,
      _ => id,
    };
  }

  String method(String code) => switch (code) {
    'card' => methodCard,
    'apple_pay' => 'Apple Pay',
    'google_pay' => 'Google Pay',
    'ideal' => methodIdeal,
    'bancontact' => methodBancontact,
    'klarna' => methodKlarna,
    'sbp' => methodSbp,
    'vietqr' => methodVietqr,
    _ => code,
  };
}

/// "Tomorrow, 10:00-12:00", or the date if it is further away.
String slotLabel(BuildContext context, DeliverySlot slot) {
  final t = context.t;
  final now = DateTime.now();
  final days =
      DateTime(slot.day.year, slot.day.month, slot.day.day).difference(DateTime(now.year, now.month, now.day)).inHours /
      24;
  final day = switch (days.round()) {
    0 => t.today,
    1 => t.tomorrow,
    _ => dayLabel(context, slot.day),
  };
  return '$day, ${t.slotHours(slot.from, slot.to)}';
}

/// 14 December, or with the weekday as a heading: Monday, 14 December. Russian weekdays come in lower case.
String dayLabel(BuildContext context, DateTime day, {bool weekday = false}) {
  final text = DateFormat(weekday ? 'EEEE, d MMMM' : 'd MMMM', context.lang).format(day);
  return text[0].toUpperCase() + text.substring(1);
}

String timeLabel(BuildContext context, DateTime at, {bool seconds = false}) =>
    DateFormat(seconds ? 'HH:mm:ss' : 'HH:mm', context.lang).format(at);

/// 9:05
String countdown(Duration left) {
  final s = left.isNegative ? 0 : left.inSeconds;
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}
