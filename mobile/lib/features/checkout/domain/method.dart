class MethodOffer {
  const MethodOffer({required this.code, required this.hold, required this.simulated});

  factory MethodOffer.fromJson(Map<String, Object?> json) =>
      MethodOffer(code: json['method']! as String, hold: json['hold']! as bool, simulated: json['simulated']! as bool);

  final String code;

  /// The money is only put on hold (a deposit on a card).
  final bool hold;
  final bool simulated;
}
