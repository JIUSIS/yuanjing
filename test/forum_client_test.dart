import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pcbeta_native/services/forum_client.dart';
import 'package:pcbeta_native/services/forum_cookie_store.dart';

void main() {
  test('persists response cookies and reuses stored cookies', () async {
    final store = _MemoryCookieStore();
    var requestCount = 0;
    final client = ForumClient(
      cookieStore: store,
      httpClient: MockClient((request) async {
        requestCount++;
        if (requestCount == 1) {
          expect(request.headers['Cookie'], isNull);
          return http.Response(
            'ok',
            200,
            headers: {
              'content-type': 'text/html; charset=utf-8',
              'set-cookie': 'auth=abc; Path=/, salt=xyz; Path=/',
            },
          );
        }

        expect(request.headers['Cookie'], contains('auth=abc'));
        expect(request.headers['Cookie'], contains('salt=xyz'));
        return http.Response(
          'ok',
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        );
      }),
    );

    await client.getText('https://www.pcbeta.com/');
    expect(store.cookies['auth'], 'abc');
    expect(store.cookies['salt'], 'xyz');

    await client.getText('https://bbs.pcbeta.com/');
  });

  test('loads persisted cookies before the first request and clears them',
      () async {
    final store = _MemoryCookieStore({'auth': 'persisted'});
    final seenCookies = <String?>[];
    final client = ForumClient(
      cookieStore: store,
      httpClient: MockClient((request) async {
        seenCookies.add(request.headers['Cookie']);
        return http.Response(
          'ok',
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        );
      }),
    );

    await client.getText('https://www.pcbeta.com/');
    await client.clearCookies();
    await client.getText('https://www.pcbeta.com/');

    expect(seenCookies.first, 'auth=persisted');
    expect(seenCookies.last, isNull);
    expect(store.cookies, isEmpty);
  });
}

class _MemoryCookieStore implements ForumCookieStore {
  _MemoryCookieStore([Map<String, String>? initial]) {
    cookies.addAll(initial ?? const {});
  }

  final cookies = <String, String>{};

  @override
  Future<Map<String, String>> loadCookies() async {
    return Map.of(cookies);
  }

  @override
  Future<void> saveCookies(Map<String, String> value) async {
    cookies
      ..clear()
      ..addAll(value);
  }

  @override
  Future<void> clearCookies() async {
    cookies.clear();
  }
}
