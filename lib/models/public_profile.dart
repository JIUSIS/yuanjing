import 'account_overview.dart';
import 'account_page.dart';

class PublicProfile {
  const PublicProfile({
    required this.title,
    required this.url,
    required this.username,
    this.uid,
    this.avatarUrl,
    this.spaceUrl,
    this.visitCount,
    this.stats = const [],
    this.profileFields = const [],
    this.actions = const [],
    this.recentThreads = const [],
  });

  final String title;
  final String url;
  final String username;
  final String? uid;
  final String? avatarUrl;
  final String? spaceUrl;
  final int? visitCount;
  final List<AccountField> stats;
  final List<AccountField> profileFields;
  final List<AccountPageItem> actions;
  final List<AccountPageItem> recentThreads;
}
