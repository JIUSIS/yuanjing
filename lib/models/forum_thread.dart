class ForumThread {
  const ForumThread({
    required this.id,
    required this.title,
    required this.url,
    this.author,
    this.createdAt,
    this.lastAuthor,
    this.lastReplyAt,
    this.titleColorValue,
    this.authorColorValue,
    this.lastAuthorColorValue,
    this.category,
    this.replies,
    this.views,
    this.isSticky = false,
    this.isLocked = false,
  });

  final String id;
  final String title;
  final String url;
  final String? author;
  final String? createdAt;
  final String? lastAuthor;
  final String? lastReplyAt;
  final int? titleColorValue;
  final int? authorColorValue;
  final int? lastAuthorColorValue;
  final String? category;
  final int? replies;
  final int? views;
  final bool isSticky;
  final bool isLocked;
}
