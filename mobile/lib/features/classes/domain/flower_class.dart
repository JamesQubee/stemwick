import '../../../core/money.dart';
import '../../../core/region.dart';

enum SeatState { free, taken, held, mine, booked }

class Seat {
  const Seat({required this.number, required this.state, this.guest, this.holdUntil});

  factory Seat.fromJson(Map<String, Object?> json) => Seat(
    number: json['seat']! as int,
    state: SeatState.values.byName(json['state']! as String),
    guest: json['guest'] as String?,
    holdUntil: switch (json['holdUntil']) {
      final String at => DateTime.parse(at).toLocal(),
      _ => null,
    },
  );

  final int number;
  final SeatState state;

  /// Who sits here, if the seat is taken.
  final String? guest;
  final DateTime? holdUntil;
}

/// One evening: a class at a certain time, with the seats around the table.
class ClassSession {
  const ClassSession({required this.id, required this.item, required this.startsAt, required this.seats});

  factory ClassSession.fromJson(Map<String, Object?> json) => ClassSession(
    id: json['id']! as String,
    item: json['item']! as String,
    startsAt: DateTime.parse(json['startsAt']! as String).toLocal(),
    seats: [for (final s in (json['seats']! as List<Object?>).cast<Map<String, Object?>>()) Seat.fromJson(s)],
  );

  final String id;
  final String item;
  final DateTime startsAt;
  final List<Seat> seats;

  int get free => seats.where((s) => s.state == SeatState.free).length;
  Seat? get mine => seats.where((s) => s.state == SeatState.mine).firstOrNull;
  Seat? get booked => seats.where((s) => s.state == SeatState.booked).firstOrNull;
}

/// What is taught, for how long and for how much.
class ClassInfo {
  const ClassInfo({required this.item, required this.minutes, required this.seats, required this.prices});

  factory ClassInfo.fromJson(Map<String, Object?> json) {
    final data = json['data']! as Map<String, Object?>;
    return ClassInfo(
      item: json['id']! as String,
      minutes: data['minutes']! as int,
      seats: data['seats']! as int,
      prices: (data['price']! as Map<String, Object?>).map((k, v) => MapEntry(k, v! as int)),
    );
  }

  final String item;
  final int minutes;
  final int seats;

  /// The full price, paid at the class. The deposit is in the shop's price list.
  final Map<String, int> prices;

  Money? priceIn(Region region) {
    final amount = prices[region.currency];
    return amount == null ? null : Money(amount, region.currency);
  }
}
