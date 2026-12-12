import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:payflow/payflow.dart' show Refused, UnknownOutcome;

import 'session.dart';

export 'session.dart' show Json, SessionStore;

/// Talks to the shop's server. Every failure ends up as one of two things: [Refused] (the server
/// understood and said no) or [UnknownOutcome] (nobody knows, safe to repeat).
class Api {
  Api({required this.base, required SessionStore session, http.Client? client}) : _http = client ?? http.Client() {
    _visitor = Visitor(base: base, store: session, send: _transport);
  }

  final Uri base;
  final http.Client _http;
  late final Visitor _visitor;

  static const _timeout = Duration(seconds: 25);

  Future<Json> get(String path) async => await _send('GET', path) as Json;
  Future<List<Json>> list(String path) async => (await _send('GET', path) as List<Object?>).cast<Json>();
  Future<Json> post(String path, {Json body = const {}, String? key}) async =>
      await _send('POST', path, body: body, key: key) as Json;
  Future<Json> delete(String path) async => await _send('DELETE', path) as Json;

  /// Open data, no session needed.
  Future<Object?> open(String path) => _send('GET', path, signedIn: false);

  Future<Object?> _send(String method, String path, {Json? body, String? key, bool signedIn = true}) async {
    final token = signedIn ? await _visitor.token() : null;
    var response = await _once(method, path, body, key, token);
    if (response.statusCode == 401 && token != null) {
      _visitor.refused(token);
      response = await _once(method, path, body, key, await _visitor.token());
      // Not a "no" to the request itself, so whoever asked must not give up on it.
      if (response.statusCode == 401) throw const UnknownOutcome('no session');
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

  Future<http.Response> _once(String method, String path, Json? body, String? key, String? token) async {
    final request = http.Request(method, base.resolve('api$path'));
    if (token != null) request.headers['authorization'] = 'Bearer $token';
    if (key != null) request.headers['idempotency-key'] = key;
    if (body != null) {
      request.headers['content-type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    return _transport(request);
  }

  Future<http.Response> _transport(http.BaseRequest request) async {
    try {
      // The whole answer, not only its first line: a body can stall too.
      return await _http.send(request).then(http.Response.fromStream).timeout(_timeout);
    } on TimeoutException catch (e) {
      throw UnknownOutcome(e);
    } on http.ClientException catch (e) {
      throw UnknownOutcome(e);
    } on Exception catch (e) {
      // SocketException and friends; dart:io is not available on the web, so it is not named here.
      throw UnknownOutcome(e);
    }
  }

  void close() => _http.close();
}
