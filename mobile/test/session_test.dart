import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:payflow/payflow.dart';
import 'package:stemwick/core/api.dart';

class _Memory implements SessionStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String? session) async => value = session;
}

/// A shop whose visitors live in Supabase.
class _Shop {
  final log = <String>[];
  final good = <String>{};
  int made = 0;
  bool supabaseOffline = false;
  bool renewalsRefused = false;

  late final client = MockClient((request) async {
    final call = '${request.method} ${request.url.path}${request.url.hasQuery ? '?${request.url.query}' : ''}';
    log.add(call);
    http.Response json(int status, Object body) => http.Response(jsonEncode(body), status);
    Json session() {
      final token = 'token-${++made}';
      good.add(token);
      return {'access_token': token, 'refresh_token': 'renew-$made', 'expires_in': 3600};
    }

    if (request.url.host == 'base.test') {
      if (supabaseOffline) throw http.ClientException('connection reset');
      expect(request.headers['apikey'], 'public-key');
      if (request.url.path.endsWith('/signup')) return json(200, session());
      if (renewalsRefused) return json(400, {'error_code': 'refresh_token_not_found'});
      return json(200, session());
    }
    return switch (request.url.path) {
      '/api/session' => json(404, {'error': 'use_supabase'}),
      '/api/config' => json(200, {
        'supabase': {'url': 'https://base.test', 'key': 'public-key'},
      }),
      _ =>
        good.contains(request.headers['authorization']?.substring('Bearer '.length))
            ? json(200, <Object>[])
            : json(401, {'error': 'signed_out'}),
    };
  });

  int count(String part) => log.where((l) => l.contains(part)).length;
}

void main() {
  late _Shop shop;
  late _Memory memory;
  Api api() => Api(base: Uri.parse('https://shop.test/'), session: memory, client: shop.client);

  setUp(() {
    shop = _Shop();
    memory = _Memory();
  });

  test('requests that start together share one sign-in', () async {
    final a = api();
    await Future.wait([a.list('/orders'), a.list('/feed'), a.list('/plans')]);
    expect(shop.count('/signup'), 1);
  });

  test('the next start of the app is the same visitor', () async {
    await api().list('/orders');
    await api().list('/orders');
    expect(shop.count('/signup'), 1);
  });

  test('an ended token is renewed once, however many requests notice', () async {
    final a = api();
    await a.list('/orders');
    shop.good.clear();
    await Future.wait([a.list('/orders'), a.list('/feed')]);
    expect(shop.count('refresh_token'), 1);
    expect(shop.count('/signup'), 1);
  });

  test('a renewal without a connection keeps the visitor and their orders', () async {
    final a = api();
    await a.list('/orders');
    shop
      ..good.clear()
      ..supabaseOffline = true;
    await expectLater(a.list('/orders'), throwsA(isA<UnknownOutcome>()));
    shop.supabaseOffline = false;
    await a.list('/orders');
    expect(shop.count('/signup'), 1);
  });

  test('a renewal that Supabase refuses starts a new visitor', () async {
    final a = api();
    await a.list('/orders');
    shop
      ..good.clear()
      ..renewalsRefused = true;
    await a.list('/orders');
    expect(shop.count('/signup'), 2);
  });
}
