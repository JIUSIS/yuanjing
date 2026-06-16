class ForumBoard {
  const ForumBoard({
    required this.name,
    required this.url,
    this.description,
    this.todayCount,
    this.threadCount,
    this.postCount,
    this.rank,
    this.lastPostTitle,
    this.lastPostUrl,
    this.lastPostAt,
    this.lastPostAuthor,
    this.iconUrl,
    this.moderators,
    this.nameColorValue,
    this.lastPostTitleColorValue,
    this.lastPostAuthorColorValue,
    this.moderatorsColorValue,
  });

  final String name;
  final String url;
  final String? description;
  final int? todayCount;
  final int? threadCount;
  final int? postCount;
  final int? rank;
  final String? lastPostTitle;
  final String? lastPostUrl;
  final String? lastPostAt;
  final String? lastPostAuthor;
  final String? iconUrl;
  final String? moderators;
  final int? nameColorValue;
  final int? lastPostTitleColorValue;
  final int? lastPostAuthorColorValue;
  final int? moderatorsColorValue;

  ForumBoard copyWith({
    String? name,
    String? url,
    String? description,
    int? todayCount,
    int? threadCount,
    int? postCount,
    int? rank,
    String? lastPostTitle,
    String? lastPostUrl,
    String? lastPostAt,
    String? lastPostAuthor,
    String? iconUrl,
    String? moderators,
    int? nameColorValue,
    int? lastPostTitleColorValue,
    int? lastPostAuthorColorValue,
    int? moderatorsColorValue,
  }) {
    return ForumBoard(
      name: name ?? this.name,
      url: url ?? this.url,
      description: description ?? this.description,
      todayCount: todayCount ?? this.todayCount,
      threadCount: threadCount ?? this.threadCount,
      postCount: postCount ?? this.postCount,
      rank: rank ?? this.rank,
      lastPostTitle: lastPostTitle ?? this.lastPostTitle,
      lastPostUrl: lastPostUrl ?? this.lastPostUrl,
      lastPostAt: lastPostAt ?? this.lastPostAt,
      lastPostAuthor: lastPostAuthor ?? this.lastPostAuthor,
      iconUrl: iconUrl ?? this.iconUrl,
      moderators: moderators ?? this.moderators,
      nameColorValue: nameColorValue ?? this.nameColorValue,
      lastPostTitleColorValue:
          lastPostTitleColorValue ?? this.lastPostTitleColorValue,
      lastPostAuthorColorValue:
          lastPostAuthorColorValue ?? this.lastPostAuthorColorValue,
      moderatorsColorValue: moderatorsColorValue ?? this.moderatorsColorValue,
    );
  }
}

class ForumSection {
  const ForumSection({
    required this.title,
    required this.boards,
    this.url,
    this.moderators,
    this.moderatorsColorValue,
  });

  final String title;
  final String? url;
  final String? moderators;
  final int? moderatorsColorValue;
  final List<ForumBoard> boards;
}
