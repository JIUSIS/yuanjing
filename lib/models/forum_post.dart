class ForumPost {
  const ForumPost({
    required this.id,
    required this.floor,
    required this.author,
    required this.postedAt,
    required this.html,
    this.authorColorValue,
    this.avatarUrl,
    this.authorProfileUrl,
    this.postUrl,
    this.attachments = const [],
  });

  final String id;
  final String floor;
  final String author;
  final String postedAt;
  final String html;
  final int? authorColorValue;
  final String? avatarUrl;
  final String? authorProfileUrl;
  final String? postUrl;
  final List<PostAttachment> attachments;
}

class PostAttachment {
  const PostAttachment({
    required this.title,
    required this.url,
    this.meta,
  });

  final String title;
  final String url;
  final String? meta;
}

class ThreadDetail {
  const ThreadDetail({
    required this.title,
    required this.url,
    required this.posts,
    this.poll,
    this.titleColorValue,
    this.views,
    this.replies,
    this.nextPageUrl,
    this.accessNotice,
  });

  final String title;
  final String url;
  final List<ForumPost> posts;
  final ThreadPoll? poll;
  final int? titleColorValue;
  final int? views;
  final int? replies;
  final String? nextPageUrl;
  final ThreadAccessNotice? accessNotice;
}

class ThreadAccessNotice {
  const ThreadAccessNotice({
    required this.title,
    required this.message,
    this.isPermissionDenied = false,
  });

  final String title;
  final String message;
  final bool isPermissionDenied;
}

class ThreadPoll {
  const ThreadPoll({
    required this.info,
    required this.options,
    required this.canVote,
    this.actionUrl,
    this.formFields = const {},
    this.multiple = false,
    this.hasVoted = false,
  });

  final String info;
  final List<PollOption> options;
  final bool canVote;
  final String? actionUrl;
  final Map<String, String> formFields;
  final bool multiple;
  final bool hasVoted;
}

class PollOption {
  const PollOption({
    required this.id,
    required this.text,
    this.percent,
    this.votes,
    this.colorValue,
  });

  final String id;
  final String text;
  final double? percent;
  final int? votes;
  final int? colorValue;
}
