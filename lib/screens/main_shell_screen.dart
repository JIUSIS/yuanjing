import 'package:flutter/material.dart';

import '../services/forum_repository.dart';
import 'discover_screen.dart';
import 'home_screen.dart';
import 'info_screen.dart';
import 'my_screen.dart';
import 'post_tab_screen.dart';

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key, required this.repository});

  final ForumRepository repository;

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int _index = 0;
  late final List<Widget?> _pages = List<Widget?>.filled(5, null);

  void _select(int index) {
    if (index == 3) {
      _pages[index] = null;
    }
    setState(() => _index = index);
  }

  Widget _pageFor(int index) {
    final existing = _pages[index];
    if (existing != null) return existing;

    final page = switch (index) {
      0 => HomeScreen(repository: widget.repository),
      1 => DiscoverScreen(
          repository: widget.repository,
          onOpenForum: () => _select(0),
          onOpenPost: () => _select(2),
          onOpenInfo: () => _select(3),
          onOpenMe: () => _select(4),
        ),
      2 => PostTabScreen(repository: widget.repository),
      3 => InfoScreen(repository: widget.repository),
      _ => MyScreen(repository: widget.repository),
    };
    _pages[index] = page;
    return page;
  }

  @override
  Widget build(BuildContext context) {
    _pageFor(_index);

    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          for (var index = 0; index < _pages.length; index++)
            _pages[index] ?? const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _select,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.forum_outlined),
            selectedIcon: Icon(Icons.forum),
            label: '论坛',
          ),
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore),
            label: '发现',
          ),
          NavigationDestination(
            icon: Icon(Icons.add_circle_outline),
            selectedIcon: Icon(Icons.add_circle),
            label: '发帖',
          ),
          NavigationDestination(
            icon: Icon(Icons.inbox_outlined),
            selectedIcon: Icon(Icons.inbox),
            label: '信息',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: '我的',
          ),
        ],
      ),
    );
  }
}
