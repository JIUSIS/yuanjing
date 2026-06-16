import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/forum_board.dart';
import '../models/forum_new_thread.dart';
import '../models/forum_thread.dart';
import '../services/forum_repository.dart';
import '../widgets/async_state.dart';
import '../widgets/board_card.dart';
import '../widgets/surface_card.dart';
import 'new_thread_screen.dart';
import 'thread_screen.dart';

class PostTabScreen extends StatefulWidget {
  const PostTabScreen({super.key, required this.repository});

  final ForumRepository repository;

  @override
  State<PostTabScreen> createState() => _PostTabScreenState();
}

class _PostTabScreenState extends State<PostTabScreen> {
  final _sections = <ForumSection>[];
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
      final sections = await widget.repository.fetchForumHome();
      if (!mounted) return;
      setState(() {
        _sections
          ..clear()
          ..addAll(sections);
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

  Future<void> _openComposer(ForumBoard board) async {
    final result = await Navigator.of(context).push<NewThreadSubmitResult>(
      MaterialPageRoute(
        builder: (_) => NewThreadScreen(
          repository: widget.repository,
          board: board,
        ),
      ),
    );
    if (!mounted || result == null || !result.success) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('主题已发布')));

    final thread = _threadFromResult(result);
    if (thread == null) return;

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ThreadScreen(
          repository: widget.repository,
          thread: thread,
          referer: board.url,
        ),
      ),
    );
  }

  ForumThread? _threadFromResult(NewThreadSubmitResult result) {
    final url = result.threadUrl;
    if (url == null || url.trim().isEmpty) return null;
    final id = RegExp(r'(?:viewthread-|tid=)(\d+)').firstMatch(url)?.group(1);
    return ForumThread(
      id: id ?? url,
      title: '刚发布的主题',
      url: url,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverAppBar(
              pinned: true,
              title: const Text('发帖'),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                child: Text(
                  '选择一个板块发布主题',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppPalette.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
            ),
            if (_loading)
              const LoadingSliver(message: '正在加载可发帖板块')
            else if (_error != null)
              ErrorSliver(
                message: '板块加载失败\n$_error',
                onRetry: _load,
              )
            else if (_sections.isEmpty)
              const EmptySliver(message: '没有找到可发帖板块')
            else
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final section = _sections[index];
                    return _PostSection(
                      section: section,
                      onOpen: _openComposer,
                    );
                  },
                  childCount: _sections.length,
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 18)),
          ],
        ),
      ),
    );
  }
}

class _PostSection extends StatelessWidget {
  const _PostSection({
    required this.section,
    required this.onOpen,
  });

  final ForumSection section;
  final ValueChanged<ForumBoard> onOpen;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
      child: SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
              color: AppPalette.surfaceSoft,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      section.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppPalette.text,
                          ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: const BoxDecoration(
                      color: AppPalette.primarySoft,
                      borderRadius: AppRadii.chip,
                    ),
                    child: Text(
                      '${section.boards.length} 板块',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: AppPalette.primaryStrong,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ),
                ],
              ),
            ),
            for (var index = 0; index < section.boards.length; index++) ...[
              if (index > 0)
                const Padding(
                  padding: EdgeInsets.only(left: 64),
                  child: Divider(height: 1),
                ),
              BoardCard(
                board: section.boards[index],
                onTap: () => onOpen(section.boards[index]),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
