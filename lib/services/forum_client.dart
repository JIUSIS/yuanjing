import 'dart:collection';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/constants.dart';
import 'forum_cookie_store.dart';

class ForumClient {
  ForumClient({http.Client? httpClient, ForumCookieStore? cookieStore})
      : _httpClient = httpClient ?? http.Client(),
        _cookieStore = cookieStore;

  final http.Client _httpClient;
  final ForumCookieStore? _cookieStore;
  final Map<String, String> _cookies = HashMap();
  bool _cookiesLoaded = false;

  Future<String> getText(
    String url, {
    String? referer,
    Map<String, String>? extraHeaders,
  }) async {
    await _ensureCookiesLoaded();
    final uri = Uri.parse(url);
    final response = await _httpClient.get(
      uri,
      headers: _headers(referer: referer, extraHeaders: extraHeaders),
    );
    await _saveCookies(response.headers['set-cookie']);

    if (response.statusCode < 200 || response.statusCode >= 400) {
      throw ForumRequestException(
        '请求失败：HTTP ${response.statusCode}',
        statusCode: response.statusCode,
        url: url,
      );
    }

    return _decodeBody(response);
  }

  Future<String> postForm(
    String url, {
    required Map<String, String> fields,
    String? referer,
    Map<String, String>? extraHeaders,
  }) async {
    await _ensureCookiesLoaded();
    final response = await _httpClient.post(
      Uri.parse(url),
      headers: _headers(
        referer: referer,
        extraHeaders: {
          'Content-Type': 'application/x-www-form-urlencoded',
          'Accept': 'text/xml,application/xml,text/html,*/*;q=0.8',
          if (extraHeaders != null) ...extraHeaders,
        },
      ),
      body: fields,
      encoding: utf8,
    );
    await _saveCookies(response.headers['set-cookie']);

    if (response.statusCode < 200 || response.statusCode >= 400) {
      throw ForumRequestException(
        '请求失败：HTTP ${response.statusCode}',
        statusCode: response.statusCode,
        url: url,
      );
    }

    return _decodeBody(response);
  }

  Map<String, String> _headers({
    String? referer,
    Map<String, String>? extraHeaders,
  }) {
    final headers = <String, String>{
      'User-Agent': PcbetaUrls.defaultUserAgent,
      'Accept':
          'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
      'Accept-Language': 'zh-CN,zh;q=0.9,en;q=0.6',
      'Cache-Control': 'no-cache',
      if (referer != null) 'Referer': referer,
      if (_cookies.isNotEmpty)
        'Cookie': _cookies.entries.map((e) => '${e.key}=${e.value}').join('; '),
    };
    if (extraHeaders != null) headers.addAll(extraHeaders);
    return headers;
  }

  String _decodeBody(http.Response response) {
    final contentType = response.headers['content-type'] ?? '';
    final charsetMatch = RegExp(
      r'charset=([^;]+)',
      caseSensitive: false,
    ).firstMatch(contentType);
    final charset = charsetMatch?.group(1)?.trim().toLowerCase();

    if (charset == 'gbk' || charset == 'gb2312') {
      return latin1.decode(response.bodyBytes, allowInvalid: true);
    }
    return utf8.decode(response.bodyBytes, allowMalformed: true);
  }

  Future<void> _ensureCookiesLoaded() async {
    if (_cookiesLoaded) return;
    _cookiesLoaded = true;
    final stored = await _cookieStore?.loadCookies();
    if (stored == null || stored.isEmpty) return;
    _cookies
      ..clear()
      ..addAll(stored);
  }

  Future<void> _saveCookies(String? header) async {
    if (header == null || header.isEmpty) return;
    var changed = false;
    for (final part in header.split(RegExp(r',(?=\s*[^;,]+=)'))) {
      final cookie = part.split(';').first.trim();
      final index = cookie.indexOf('=');
      if (index <= 0) continue;
      _cookies[cookie.substring(0, index)] = cookie.substring(index + 1);
      changed = true;
    }
    if (changed) await _cookieStore?.saveCookies(_cookies);
  }

  Future<void> clearCookies() async {
    _cookies.clear();
    _cookiesLoaded = true;
    await _cookieStore?.clearCookies();
  }

  bool get hasCookies => _cookies.isNotEmpty;

  void close() => _httpClient.close();
}

class ForumRequestException implements Exception {
  const ForumRequestException(
    this.message, {
    required this.statusCode,
    required this.url,
  });

  final String message;
  final int statusCode;
  final String url;

  @override
  String toString() => '$message ($url)';
}
