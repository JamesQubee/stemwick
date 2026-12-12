import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:payflow/payflow.dart' show UnknownOutcome;

typedef Json = Map<String, Object?>;

abstract interface class SessionStore {
  Future<String?> read();
  Future<void> write(String? session);
}

/// Who the visitor is. Nobody has to register to buy flowers, but everybody gets an account of their
/// own, so the database can keep one visitor's orders away from another's.
class Session {
  const Session({required this.token, this.renewal, this.until});

  final String token;

  /// Supabase gives short tokens and a second one to renew them with.
  final String? renewal;
  final DateTime? until;

  bool endsBy(DateTime time) => until != null && !until!.isAfter(time);

  String write() => jsonEncode({'token': token, 'renewal': ?renewal, 'until': ?until?.millisecondsSinceEpoch});

  static Session? read(String? stored) {
    if (stored == null) return null;
    try {
      final json = jsonDecode(stored) as Json;
      final until = json['until'] as int?;
      return Session(
        token: json['token']! as String,
        renewal: json['renewal'] as String?,
        until: until == null ? null : DateTime.fromMillisecondsSinceEpoch(until),
      );
    } on Object {
      return null;
    }
  }
}

/// Opens and renews the visitor's session: at Supabase when the shop uses it, otherwise at the shop.
class Visitor {
  Visitor({required this.base, required this.store, required this.send, DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final Uri base;
  final SessionStore store;
  final Future<http.Response> Function(http.BaseRequest request) send;
  final DateTime Function() _now;

  Session? _session;
  Future<String>? _opening;

  /// All requests that need a session at the same time share one sign-in.
  Future<String> token() async {
    final known = _session ??= Session.read(await store.read());
    if (known != null && !known.endsBy(_now().add(const Duration(minutes: 1)))) return known.token;
    return _opening ??= _open(known).whenComplete(() => _opening = null);
  }

  /// The server did not accept [token]. If another request has replaced it meanwhile, nothing is lost.
  void refused(String token) {
    final known = _session;
    if (known == null || known.token != token) return;
    _session = Session(token: token, renewal: known.renewal, until: DateTime.fromMillisecondsSinceEpoch(0));
  }

  Future<String> _open(Session? old) async {
    // Another tab may have renewed the session already. Using the old renewal token once more would
    // end it for both.
    final stored = Session.read(await store.read());
    if (stored != null && stored.token != old?.token && !stored.endsBy(_now().add(const Duration(minutes: 1)))) {
      _session = stored;
      return stored.token;
    }
    // A failed connection ends here with an exception and keeps the old session: the orders belong to it.
    final renewed = old?.renewal == null ? null : await _renew(old!.renewal!);
    final session = renewed ?? await _begin();
    _session = session;
    await store.write(session.write());
    return session.token;
  }

  Future<Session> _begin() async {
    final answer = await send(http.Request('POST', base.resolve('api/session')));
    if (answer.statusCode == 200) return Session(token: _json(answer)['token']! as String);
    if (answer.statusCode != 404) throw UnknownOutcome('no session: HTTP ${answer.statusCode}');
    return await _supabase('signup', const {}) ?? (throw const UnknownOutcome('no session: Supabase said no'));
  }

  Future<Session?> _renew(String renewal) => _supabase('token?grant_type=refresh_token', {'refresh_token': renewal});

  /// Null means Supabase understood and refused.
  Future<Session?> _supabase(String path, Json body) async {
    final shop = await send(http.Request('GET', base.resolve('api/config')));
    if (shop.statusCode != 200) throw UnknownOutcome('no config: HTTP ${shop.statusCode}');
    final config = _json(shop)['supabase'] as Json?;
    if (config == null) return null;
    final request = http.Request('POST', Uri.parse('${config['url']}/auth/v1/$path'))
      ..headers['apikey'] = config['key']! as String
      ..headers['content-type'] = 'application/json'
      ..body = jsonEncode(body);
    final answer = await send(request);
    if (answer.statusCode == 429 || answer.statusCode >= 500) throw UnknownOutcome('HTTP ${answer.statusCode}');
    if (answer.statusCode != 200) return null;
    final json = _json(answer);
    return Session(
      token: json['access_token']! as String,
      renewal: json['refresh_token']! as String,
      until: _now().add(Duration(seconds: json['expires_in']! as int)),
    );
  }

  Json _json(http.Response answer) {
    try {
      return jsonDecode(utf8.decode(answer.bodyBytes)) as Json;
    } on Object catch (e) {
      throw UnknownOutcome(e);
    }
  }
}
