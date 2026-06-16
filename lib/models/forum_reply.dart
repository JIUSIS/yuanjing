class ReplyFormInfo {
  const ReplyFormInfo({
    required this.actionUrl,
    this.formFields = const {},
  });

  final String actionUrl;
  final Map<String, String> formFields;
}

class ReplySubmitResult {
  const ReplySubmitResult({
    required this.success,
    this.message,
  });

  final bool success;
  final String? message;
}
