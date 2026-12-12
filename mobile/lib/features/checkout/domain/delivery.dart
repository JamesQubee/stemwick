class DeliverySlot {
  const DeliverySlot(this.day, this.from);

  /// Reads the form the server stores: 2026-12-13T10.
  static DeliverySlot? parse(Object? code) {
    final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})T(\d{2})$').firstMatch('$code');
    if (m == null) return null;
    return DeliverySlot(DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!)), int.parse(m[4]!));
  }

  final DateTime day;
  final int from;
  int get to => from + 2;

  String get code => '${day.toIso8601String().substring(0, 10)}T${from.toString().padLeft(2, '0')}';

  @override
  bool operator ==(Object other) => other is DeliverySlot && other.code == code;
  @override
  int get hashCode => code.hashCode;
}

/// The next six two-hour windows. The florist needs three hours, the last car leaves at 18:00.
List<DeliverySlot> deliverySlots(DateTime now) {
  final out = <DeliverySlot>[];
  for (var d = 0; out.length < 6; d++) {
    final day = DateTime(now.year, now.month, now.day + d);
    for (final from in const [10, 14, 18]) {
      if (DateTime(day.year, day.month, day.day, from).difference(now) >= const Duration(hours: 3)) {
        out.add(DeliverySlot(day, from));
      }
    }
  }
  return out.sublist(0, 6);
}
