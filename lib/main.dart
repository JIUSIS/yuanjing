import 'package:flutter/material.dart';

import 'core/app_theme.dart';
import 'screens/main_shell_screen.dart';
import 'services/forum_client.dart';
import 'services/forum_cookie_store.dart';
import 'services/forum_repository.dart';

void main() {
  runApp(const PcbetaApp());
}

class PcbetaApp extends StatefulWidget {
  const PcbetaApp({super.key, this.repository});

  final ForumRepository? repository;

  @override
  State<PcbetaApp> createState() => _PcbetaAppState();
}

class _PcbetaAppState extends State<PcbetaApp> {
  late final ForumRepository repository;

  @override
  void initState() {
    super.initState();
    repository = widget.repository ??
        ForumRepository(
          ForumClient(cookieStore: const SecureForumCookieStore()),
        );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '远景论坛',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: MainShellScreen(repository: repository),
    );
  }
}
