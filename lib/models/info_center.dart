class InfoCategory {
  const InfoCategory({
    required this.id,
    required this.title,
    required this.url,
  });

  final String id;
  final String title;
  final String url;
}

class InfoPage {
  const InfoPage({
    required this.title,
    required this.url,
    this.categories = const [],
    this.items = const [],
    this.nextPageUrl,
  });

  final String title;
  final String url;
  final List<InfoCategory> categories;
  final List<InfoItem> items;
  final String? nextPageUrl;
}

class InfoItem {
  const InfoItem({
    required this.id,
    required this.time,
    required this.summary,
    this.actor,
    this.actorUrl,
    this.avatarUrl,
    this.targetTitle,
    this.targetUrl,
    this.viewUrl,
    this.ignoreUrl,
    this.iconHint,
  });

  final String id;
  final String time;
  final String summary;
  final String? actor;
  final String? actorUrl;
  final String? avatarUrl;
  final String? targetTitle;
  final String? targetUrl;
  final String? viewUrl;
  final String? ignoreUrl;
  final String? iconHint;
}
