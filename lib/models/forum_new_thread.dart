class NewThreadFormInfo {
  const NewThreadFormInfo({
    required this.pageUrl,
    required this.actionUrl,
    this.formFields = const {},
    this.typeOptions = const [],
  });

  final String pageUrl;
  final String actionUrl;
  final Map<String, String> formFields;
  final List<ThreadTypeOption> typeOptions;
}

class ThreadTypeOption {
  const ThreadTypeOption({
    required this.value,
    required this.label,
  });

  final String value;
  final String label;
}

class NewThreadSubmitResult {
  const NewThreadSubmitResult({
    required this.success,
    this.message,
    this.threadUrl,
  });

  final bool success;
  final String? message;
  final String? threadUrl;
}
