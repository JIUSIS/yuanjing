class ProfileEditFormInfo {
  const ProfileEditFormInfo({
    required this.pageUrl,
    required this.actionUrl,
    required this.formFields,
    required this.fields,
  });

  final String pageUrl;
  final String actionUrl;
  final Map<String, String> formFields;
  final List<ProfileEditField> fields;
}

class ProfileEditField {
  const ProfileEditField({
    required this.name,
    required this.label,
    required this.value,
    required this.type,
    this.options = const [],
    this.help,
  });

  final String name;
  final String label;
  final String value;
  final ProfileEditFieldType type;
  final List<ProfileEditOption> options;
  final String? help;
}

class ProfileEditOption {
  const ProfileEditOption({
    required this.value,
    required this.label,
  });

  final String value;
  final String label;
}

enum ProfileEditFieldType { text, select }

class ProfileSubmitResult {
  const ProfileSubmitResult({
    required this.success,
    this.message,
  });

  final bool success;
  final String? message;
}
