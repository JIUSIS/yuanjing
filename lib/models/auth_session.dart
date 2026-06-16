class LoginFormInfo {
  const LoginFormInfo({
    required this.actionUrl,
    required this.formHash,
    required this.loginHash,
    required this.referer,
    this.formFields = const {},
  });

  final String actionUrl;
  final String formHash;
  final String loginHash;
  final String referer;
  final Map<String, String> formFields;
}

class AuthSession {
  const AuthSession({
    required this.username,
    this.profileUrl,
    this.logoutUrl,
  });

  final String username;
  final String? profileUrl;
  final String? logoutUrl;
}

class LoginResult {
  const LoginResult({
    required this.success,
    this.session,
    this.message,
  });

  final bool success;
  final AuthSession? session;
  final String? message;
}
