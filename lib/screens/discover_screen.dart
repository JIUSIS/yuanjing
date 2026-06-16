import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/constants.dart';
import '../models/account_page.dart';
import '../models/forum_board.dart';
import '../models/forum_thread.dart';
import '../services/forum_repository.dart';
import '../widgets/async_state.dart';
import '../widgets/surface_card.dart';
import 'account_page_screen.dart';
import 'board_screen.dart';
import 'thread_screen.dart';

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({
    super.key,
    required this.repository,
    required this.onOpenForum,
    required this.onOpenPost,
    required this.onOpenInfo,
    required this.onOpenMe,
  });

  final ForumRepository repository;
  final VoidCallback onOpenForum;
  final VoidCallback onOpenPost;
  final VoidCallback onOpenInfo;
  final VoidCallback onOpenMe;

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  AccountPage? _page;
  bool _loading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final page = await widget.repository.fetchDiscoverPage();
      if (!mounted) return;
      setState(() {
        _page = page;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  void _openItem(AccountPageItem item) {
    final url = item.url;
    if (url == null || url.isEmpty) return;

    if (_openShellDestination(item, url)) return;
    final referer = _page?.url ?? PcbetaUrls.siteHome;

    final threadId =
        RegExp(r'(?:viewthread-|tid=)(\d+)').firstMatch(url)?.group(1);
    if (threadId != null) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ThreadScreen(
            repository: widget.repository,
            thread: ForumThread(
              id: threadId,
              title: item.title,
              url: url,
            ),
            referer: referer,
          ),
        ),
      );
      return;
    }

    if (_looksLikeBoardUrl(url)) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => BoardScreen(
            repository: widget.repository,
            board: ForumBoard(name: item.title, url: url),
          ),
        ),
      );
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AccountPageScreen(
          repository: widget.repository,
          title: item.title,
          url: url,
          referer: referer,
        ),
      ),
    );
  }

  bool _openShellDestination(AccountPageItem item, String url) {
    final title = item.title.trim();
    if (title == '论坛' && url.contains('forum.php')) {
      widget.onOpenForum();
      return true;
    }
    if (title == '发布' || url.contains('mod=misc&action=nav')) {
      widget.onOpenPost();
      return true;
    }
    if (title == '信息' ||
        title == '消息' ||
        title == '提醒' ||
        url.contains('do=notice') ||
        url.contains('do=pm')) {
      widget.onOpenInfo();
      return true;
    }
    if (title == '我的' || url.contains('mycenter=1')) {
      widget.onOpenMe();
      return true;
    }
    return false;
  }

  bool _looksLikeBoardUrl(String url) {
    return url.contains('mod=forumdisplay') ||
        RegExp(r'forum-[A-Za-z0-9_]+-\d+\.html').hasMatch(url);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            if (_loading)
              const LoadingSliver(message: '正在加载发现入口')
            else if (_error != null)
              ErrorSliver(
                message: '发现页加载失败\n$_error',
                onRetry: _load,
              )
            else
              _DiscoverLinks(
                items: _page?.items ?? const [],
                onOpen: _openItem,
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 18)),
          ],
        ),
      ),
    );
  }
}

class _DiscoverLinkCard extends StatelessWidget {
  const _DiscoverLinkCard({
    required this.item,
    required this.onOpen,
    required this.icon,
  });

  final AccountPageItem item;
  final ValueChanged<AccountPageItem> onOpen;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      onTap: () => onOpen(item),
      child: ListTile(
        leading: Container(
          width: 36,
          height: 36,
          decoration: const BoxDecoration(
            color: AppPalette.primarySoft,
            borderRadius: AppRadii.card,
          ),
          child: Icon(icon, size: 20, color: AppPalette.primaryStrong),
        ),
        title: Text(
          item.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}

class _DiscoverLinks extends StatelessWidget {
  const _DiscoverLinks({
    required this.items,
    required this.onOpen,
  });

  final List<AccountPageItem> items;
  final ValueChanged<AccountPageItem> onOpen;

  @override
  Widget build(BuildContext context) {
    final usefulItems = items
        .where((item) => item.url != null && item.title.trim().isNotEmpty)
        .take(3)
        .toList();

    if (usefulItems.isEmpty) {
      return const EmptySliver(message: '暂时没有解析到发现入口');
    }

    return SliverSafeArea(
      sliver: SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              if (index.isOdd) return const SizedBox(height: 8);
              final item = usefulItems[index ~/ 2];
              return _DiscoverLinkCard(
                item: item,
                onOpen: onOpen,
                icon: _iconFor(item.title),
              );
            },
            childCount: usefulItems.length * 2 - 1,
          ),
        ),
      ),
    );
  }

  IconData _iconFor(String title) {
    if (title.contains('主题') || title.contains('帖子')) {
      return Icons.article_outlined;
    }
    if (title.contains('日志')) return Icons.edit_note_outlined;
    if (title.contains('任务')) return Icons.task_alt;
    if (title.contains('消息') || title.contains('提醒')) {
      return Icons.inbox_outlined;
    }
    if (title.contains('好友')) return Icons.people_alt_outlined;
    if (title.contains('资料')) return Icons.manage_accounts_outlined;
    if (title.contains('收藏')) return Icons.bookmarks_outlined;
    return Icons.explore_outlined;
  }
}
