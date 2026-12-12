import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:payflow/payflow.dart' show Refused, UnknownOutcome;

typedef Json = Map<String, Object?>;

abstract interface class SessionStore {
  Future<String?> read();
  Future<void> write(String? token);
}

/// Talks to the shop's server. Every failure ends up as one of two things: [Refused] (the server
/// understood and said no) or [UnknownOutcome] (nobody knows, safe to repeat).
class Api {
  Api({required this.base, required this.session, http.Client? client}) : _http = client ?? http.Client();

  final Uri base;
  final SessionStore session;
  final http.Client _http;
  String? _token;
  Future<String>? _signingIn;

  static const _timeout = Duration(seconds: 25);

  Future<Json> get(String path) async => await _send('GET', path) as Json;
  Future<List<Json>> list(String path) async => (await _send('GET', path) as List<Object?>).cast<Json>();
  Future<Json> post(String path, {Json body = const {}, String? key}) async =>
      await _send('POST', path, body: body, key: key) as Json;
  Future<Json> delete(String path) async => await _send('DELETE', path) as Json;

  /// Open data, no session needed.
  Future<Object?> open(String path) => _send('GET', path, signedIn: false);

  Future<Object?> _send(String method, String path, {Json? body, String? key, bool signedIn = true}) async {
    var response = await _once(method, path, body, key, signedIn);
    if (response.statusCode == 401 && signedIn) {
      // The guest session has run out; a new one is as good, the old orders are gone with it.
      _token = null;
      await session.write(null);
      response = await _once(method, path, body, key, signedIn);
    }
    final Object? data;
    try {
      data = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException catch (e) {
      // A proxy's error page, not our server.
      throw UnknownOutcome(e);
    }
    if (response.statusCode >= 500) throw UnknownOutcome('HTTP ${response.statusCode}');
    if (response.statusCode >= 400) {
      final error = data is Json ? data : const <String, Object?>{};
      throw Refused(error['error'] as String? ?? 'http_${response.statusCode}', error['detail'] as Json? ?? const {});
    }
    return data;
  }

  Future<http.Response> _once(String method, String path, Json? body, String? key, bool signedIn) async {
    final request = http.Request(method, base.resolve('api$path'));
    if (signedIn) request.headers['authorization'] = 'Bearer ${await _signIn()}';
    if (key != null) request.headers['idempotency-key'] = key;
    if (body != null) {
      request.headers['content-type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    return _transport(request);
  }

  Future<http.Response> _transport(http.BaseRequest request) async {
    try {
      return await http.Response.fromStream(await _http.send(request).timeout(_timeout));
    } on TimeoutException catch (e) {
      throw UnknownOutcome(e);
    } on http.ClientException catch (e) {
      throw UnknownOutcome(e);
    } on Exception catch (e) {
      // SocketException and friends; dart:io is not available on the web, so it is not named here.
      throw UnknownOutcome(e);
    }
  }

  /// All requests that start without a session share one sign-in.
  Future<String> _signIn() async {
    final known = _token ??= await session.read();
    if (known != null) return known;
    return _signingIn ??= _createSession().whenComplete(() => _signingIn = null);
  }

  Future<String> _createSession() async {
    final response = await _transport(http.Request('POST', base.resolve('api/session')));
    if (response.statusCode != 200) throw UnknownOutcome('no session: HTTP ${response.statusCode}');
    final token = (jsonDecode(response.body) as Json)['token']! as String;
    await session.write(token);
    return _token = token;
  }

  void close() => _http.close();
}
