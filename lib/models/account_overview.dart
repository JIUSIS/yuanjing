import 'auth_session.dart';

class AccountOverview {
  const AccountOverview({
    required this.session,
    this.profileFields = const [],
    this.credits = const [],
    this.groupName,
    this.groupProgress,
    this.shortcuts = const [],
    this.avatarUrl,
  });

  final AuthSession session;
  final List<AccountField> profileFields;
  final List<AccountField> credits;
  final String? groupName;
  final String? groupProgress;
  final List<AccountShortcut> shortcuts;
  final String? avatarUrl;
}

class AccountField {
  const AccountField({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;
}

class AccountShortcut {
  const AccountShortcut({
    required this.title,
    required this.subtitle,
    required this.url,
  });

  final String title;
  final String subtitle;
  final String url;
}
