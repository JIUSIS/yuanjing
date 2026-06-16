import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/forum_board.dart';
import '../models/forum_new_thread.dart';
import '../models/forum_thread.dart';
import '../services/forum_repository.dart';
import '../widgets/async_state.dart';
import '../widgets/surface_card.dart';
import '../widgets/thread_tile.dart';
import 'new_thread_screen.dart';
import 'thread_screen.dart';

class BoardScreen extends StatefulWidget {
  const BoardScreen({
    super.key,
    required this.repository,
    required this.board,
  });

  final ForumRepository repository;
  final ForumBoard board;

  @override
  State<BoardScreen> createState() => _BoardScreenState();
}

class _BoardScreenState extends State<BoardScreen> {
  final _controller = ScrollController();
  final _threads = <ForumThread>[];
  String? _nextPageUrl;
  bool _loading = true;
  bool _loadingMore = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
    _loadFirstPage();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadFirstPage() async {
    setState(() {
      _loading = true;
      _error = null;
      _threads.clear();
      _nextPageUrl = null;
    });

    try {
      final page = await widget.repository.fetchBoard(widget.board.url);
      if (!mounted) return;
      setState(() {
        _threads.addAll(page.threads);
        _nextPageUrl = page.nextPageUrl;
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

  Future<void> _loadMore() async {
    final next = _nextPageUrl;
    if (next == null || _loadingMore || _loading) return;
    setState(() => _loadingMore = true);

    try {
      final page =
          await widget.repository.fetchBoard(next, referer: widget.board.url);
      final known = _threads.map((thread) => thread.id).toSet();
      if (!mounted) return;
      setState(() {
        _threads
            .addAll(page.threads.where((thread) => !known.contains(thread.id)));
        _nextPageUrl = page.nextPageUrl;
        _loadingMore = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingMore = false);
    }
  }

  void _onScroll() {
    if (!_controller.hasClients) return;
    final position = _controller.position;
    if (position.pixels > position.maxScrollExtent - 600) {
      _loadMore();
    }
  }

  Future<void> _openNewThread() async {
    final result = await Navigator.of(context).push<NewThreadSubmitResult>(
      MaterialPageRoute(
        builder: (_) => NewThreadScreen(
          repository: widget.repository,
          board: widget.board,
        ),
      ),
    );
    if (!mounted || result == null || !result.success) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('主题已发布')));

    final thread = _threadFromNewThreadResult(result);
    if (thread != null) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ThreadScreen(
            repository: widget.repository,
            thread: thread,
            referer: widget.board.url,
          ),
        ),
      );
    }

    if (mounted) await _loadFirstPage();
  }

  ForumThread? _threadFromNewThreadResult(NewThreadSubmitResult result) {
    final url = result.threadUrl;
    if (url == null || url.trim().isEmpty) return null;
    final id = RegExp(r'(?:viewthread-|tid=)(\d+)').firstMatch(url)?.group(1);
    return ForumThread(
      id: id ?? url,
      title: '刚发布的主题',
      url: url,
    );
  }

  Future<void> _openThread(ForumThread thread) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ThreadScreen(
          repository: widget.repository,
          thread: thread,
          referer: widget.board.url,
        ),
      ),
    );
  }

  bool _isAnnouncementThread(ForumThread thread) {
    final category = thread.category?.trim() ?? '';
    if (category.contains('公告')) return true;

    final title = thread.title.trim();
    return thread.isSticky &&
        (title.startsWith('公告') ||
            title.startsWith('[公告]') ||
            title.startsWith('【公告】'));
  }

  @override
  Widget build(BuildContext context) {
    final announcementThreads =
        _threads.where(_isAnnouncementThread).toList(growable: false);
    final normalThreads = _threads
        .where((thread) => !_isAnnouncementThread(thread))
        .toList(growable: false);

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _loadFirstPage,
        child: CustomScrollView(
          controller: _controller,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverAppBar(
              pinned: true,
              title: Text(
                widget.board.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              actions: [
                IconButton(
                  tooltip: '发表主题',
                  onPressed: _openNewThread,
                  icon: const Icon(Icons.edit_square),
                ),
              ],
            ),
            if (_loading)
              const LoadingSliver(message: '正在加载帖子')
            else if (_error != null)
              ErrorSliver(
                message: '帖子列表加载失败\n$_error',
                onRetry: _loadFirstPage,
              )
            else if (_threads.isEmpty)
              const EmptySliver(message: '这个板块暂时没有解析到主题')
            else ...[
              if (announcementThreads.isNotEmpty)
                SliverToBoxAdapter(
                  child: _AnnouncementBanner(
                    threads: announcementThreads,
                    onOpenThread: _openThread,
                  ),
                ),
              if (normalThreads.isNotEmpty)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        if (index.isOdd) return const SizedBox(height: 8);
                        final thread = normalThreads[index ~/ 2];
                        return ThreadTile(
                          thread: thread,
                          onTap: () => _openThread(thread),
                        );
                      },
                      childCount: normalThreads.length * 2 - 1,
                    ),
                  ),
                ),
            ],
            if (_loadingMore)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(
                      child: CircularProgressIndicator(strokeWidth: 2.5)),
                ),
              )
            else if (!_loading && _nextPageUrl == null && _threads.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Center(
                    child: Text(
                      '没有更多了',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppPalette.textMuted,
                          ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AnnouncementBanner extends StatelessWidget {
  const _AnnouncementBanner({
    required this.threads,
    required this.onOpenThread,
  });

  final List<ForumThread> threads;
  final ValueChanged<ForumThread> onOpenThread;

  @override
  Widget build(BuildContext context) {
    final visibleThreads = threads.take(3).toList(growable: false);
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
      child: SurfaceCard(
        color: AppPalette.primarySoft,
        borderColor: AppPalette.borderStrong,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: const BoxDecoration(
                      color: AppPalette.surface,
                      borderRadius: AppRadii.card,
                    ),
                    child: const Icon(
                      Icons.campaign_outlined,
                      size: 20,
                      color: AppPalette.primaryStrong,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '板块公告',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: AppPalette.primaryStrong,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  if (threads.length > visibleThreads.length)
                    Text(
                      '+${threads.length - visibleThreads.length}',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: AppPalette.textMuted,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                ],
              ),
            ),
            for (var index = 0; index < visibleThreads.length; index++) ...[
              if (index > 0)
                const Divider(
                  height: 1,
                  indent: 14,
                  endIndent: 14,
                ),
              _AnnouncementRow(
                thread: visibleThreads[index],
                onTap: () => onOpenThread(visibleThreads[index]),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AnnouncementRow extends StatelessWidget {
  const _AnnouncementRow({
    required this.thread,
    required this.onTap,
  });

  final ForumThread thread;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return InkWell(
      borderRadius: AppRadii.card,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    thread.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppPalette.text,
                      fontWeight: FontWeight.w800,
                      height: 1.35,
                    ),
                  ),
                  if (thread.author != null || thread.createdAt != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      [
                        if (thread.author != null) thread.author,
                        if (thread.createdAt != null) thread.createdAt,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppPalette.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              Icons.chevron_right,
              color: AppPalette.primaryStrong,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
