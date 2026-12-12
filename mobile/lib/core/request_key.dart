import 'dart:math';

/// Names one intention of the customer ("return this stem"). Sent with the request, so that the server
/// carries it out once, however often the request arrives.
String newRequestKey() {
  final random = Random.secure();
  return List.generate(32, (_) => random.nextInt(16).toRadixString(16)).join();
}
