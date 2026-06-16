class PrivateMessageThread {
  const PrivateMessageThread({
    required this.title,
    required this.url,
    required this.messages,
    this.participantName,
    this.participantUrl,
    this.messageCount,
    this.replyForm,
  });

  final String title;
  final String url;
  final String? participantName;
  final String? participantUrl;
  final int? messageCount;
  final List<PrivateMessageEntry> messages;
  final PrivateMessageFormInfo? replyForm;
}

class PrivateMessageEntry {
  const PrivateMessageEntry({
    required this.id,
    required this.author,
    required this.html,
    this.authorUrl,
    this.avatarUrl,
    this.time,
  });

  final String id;
  final String author;
  final String html;
  final String? authorUrl;
  final String? avatarUrl;
  final String? time;
}

class PrivateMessageFormInfo {
  const PrivateMessageFormInfo({
    required this.pageUrl,
    required this.actionUrl,
    this.formFields = const {},
    this.recipientName,
  });

  final String pageUrl;
  final String actionUrl;
  final Map<String, String> formFields;
  final String? recipientName;
}

class PrivateMessageSubmitResult {
  const PrivateMessageSubmitResult({
    required this.success,
    this.message,
  });

  final bool success;
  final String? message;
}
