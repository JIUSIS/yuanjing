import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract class ForumCookieStore {
  Future<Map<String, String>> loadCookies();

  Future<void> saveCookies(Map<String, String> cookies);

  Future<void> clearCookies();
}

class SecureForumCookieStore implements ForumCookieStore {
  const SecureForumCookieStore({
    FlutterSecureStorage storage = const FlutterSecureStorage(
      aOptions: AndroidOptions(storageNamespace: 'pcbeta_native_forum'),
    ),
  }) : _storage = storage;

  static const _key = 'pcbeta.forum.cookies.v1';

  final FlutterSecureStorage _storage;

  @override
  Future<Map<String, String>> loadCookies() async {
    final raw = await _storage.read(key: _key);
    if (raw == null || raw.isEmpty) return const {};

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const {};
      return decoded.map(
        (key, value) => MapEntry(key.toString(), value.toString()),
      );
    } catch (_) {
      return const {};
    }
  }

  @override
  Future<void> saveCookies(Map<String, String> cookies) async {
    if (cookies.isEmpty) {
      await clearCookies();
      return;
    }
    await _storage.write(key: _key, value: jsonEncode(cookies));
  }

  @override
  Future<void> clearCookies() {
    return _storage.delete(key: _key);
  }
}
