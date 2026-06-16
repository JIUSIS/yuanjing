class AccountPage {
  const AccountPage({
    required this.title,
    required this.url,
    this.items = const [],
  });

  final String title;
  final String url;
  final List<AccountPageItem> items;
}

class AccountPageItem {
  const AccountPageItem({
    required this.title,
    this.subtitle,
    this.url,
  });

  final String title;
  final String? subtitle;
  final String? url;
}
