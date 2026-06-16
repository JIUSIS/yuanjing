import 'constants.dart';

Uri resolvePcbetaUri(String raw, {String base = PcbetaUrls.forumHome}) {
  final value = raw.trim().replaceAll('&amp;', '&');
  if (value.isEmpty || value.startsWith('javascript:')) {
    return Uri.parse(base);
  }
  if (value.startsWith('//')) {
    return Uri.parse('https:$value');
  }
  final uri = Uri.tryParse(value);
  if (uri != null && uri.hasScheme) {
    return uri;
  }
  return Uri.parse(base).resolve(value);
}

bool isPcbetaForumUri(Uri uri) {
  final host = uri.host.toLowerCase();
  return host == 'bbs.pcbeta.com' ||
      host == 'www.pcbeta.com' ||
      host == 'pcbeta.com';
}

bool isPcbetaUserSpaceUri(Uri uri) {
  if (uri.host.toLowerCase() != 'i.pcbeta.com') return false;
  if (pcbetaUserIdFromUri(uri) != null) return true;
  return uri.path.endsWith('/home.php') &&
      uri.queryParameters['mod'] == 'space';
}

String? pcbetaThreadIdFromUri(Uri uri) {
  final staticMatch = RegExp(r'viewthread-(\d+)-').firstMatch(uri.path);
  if (staticMatch != null) return staticMatch.group(1);

  final query = uri.queryParameters;
  return query['tid'] ?? query['ptid'];
}

String? pcbetaUserIdFromUri(Uri uri) {
  final staticMatch = RegExp(r'space-uid-(\d+)\.html').firstMatch(uri.path);
  if (staticMatch != null) return staticMatch.group(1);

  if (RegExp(r'^\d+$').hasMatch(uri.query)) return uri.query;

  final query = uri.queryParameters;
  if (query['mod'] == 'space') return query['uid'];
  return null;
}

String pageUrl(String firstPageUrl, int page) {
  if (page <= 1) return firstPageUrl;

  final staticForum = RegExp(r'forum-([A-Za-z0-9_]+)-\d+\.html');
  final staticThread = RegExp(r'viewthread-(\d+)-\d+-(\d+)\.html');

  if (staticForum.hasMatch(firstPageUrl)) {
    return firstPageUrl.replaceFirstMapped(
      staticForum,
      (match) => 'forum-${match.group(1)}-$page.html',
    );
  }

  if (staticThread.hasMatch(firstPageUrl)) {
    return firstPageUrl.replaceFirstMapped(
      staticThread,
      (match) => 'viewthread-${match.group(1)}-$page-${match.group(2)}.html',
    );
  }

  final uri = Uri.parse(firstPageUrl);
  final query = Map<String, String>.from(uri.queryParameters);
  query['page'] = '$page';
  return uri.replace(queryParameters: query).toString();
}
