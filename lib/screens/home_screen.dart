import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/constants.dart';
import '../models/forum_board.dart';
import '../services/forum_repository.dart';
import '../widgets/async_state.dart';
import '../widgets/board_card.dart';
import '../widgets/surface_card.dart';
import 'account_page_screen.dart';
import 'board_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.repository});

  final ForumRepository repository;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _searchController = TextEditingController();
  final _sections = <ForumSection>[];
  _ForumSearchMode _searchMode = _ForumSearchMode.posts;
  bool _loading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      try {
        await widget.repository.refreshSession();
      } catch (_) {}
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

  void _openSearchSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) {
        var mode = _searchMode;
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                14,
                16,
                MediaQuery.viewInsetsOf(context).bottom + 16,
              ),
              child: _ForumSearchPanel(
                controller: _searchController,
                mode: mode,
                onModeChanged: (value) {
                  setSheetState(() => mode = value);
                  setState(() => _searchMode = value);
                },
                onSubmit: () => _submitSearch(sheetContext: sheetContext),
              ),
            );
          },
        );
      },
    );
  }

  void _submitSearch({BuildContext? sheetContext}) {
    final query = _searchController.text.trim();
    if (query.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('先输入要搜索的内容')));
      return;
    }

    final mode = _searchMode;
    if (sheetContext != null) {
      Navigator.of(sheetContext).pop();
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AccountPageScreen(
          repository: widget.repository,
          title: mode == _ForumSearchMode.posts ? '搜索帖子：$query' : '搜索用户：$query',
          url: _searchUrl(query, mode),
          referer: PcbetaUrls.forumHome,
          publicPage: true,
        ),
      ),
    );
  }

  String _searchUrl(String query, _ForumSearchMode mode) {
    final parameters = <String, String>{
      'mod': mode == _ForumSearchMode.posts ? 'forum' : 'user',
      'srchtxt': query,
      'searchsubmit': 'yes',
    };
    if (mode == _ForumSearchMode.posts) {
      parameters.addAll({
        'orderby': 'dateline',
        'ascdesc': 'desc',
      });
    }
    return Uri.parse(PcbetaUrls.search)
        .replace(queryParameters: parameters)
        .toString();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _reload,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverAppBar(
              pinned: true,
              title: const Text('远景论坛'),
              actions: [
                IconButton(
                  tooltip: '搜索',
                  onPressed: _openSearchSheet,
                  icon: const Icon(Icons.search),
                ),
              ],
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                child: Text(
                  '论坛首页 · 分区浏览',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppPalette.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
            ),
            if (_loading)
              const LoadingSliver(message: '正在加载论坛首页')
            else if (_error != null)
              ErrorSliver(
                message: '论坛首页加载失败\n$_error',
                onRetry: _reload,
              )
            else if (_sections.isEmpty)
              const EmptySliver(message: '没有找到可浏览的板块')
            else
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final section = _sections[index];
                    return _SectionBlock(
                      section: section,
                      repository: widget.repository,
                    );
                  },
                  childCount: _sections.length,
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      ),
    );
  }
}

enum _ForumSearchMode { posts, users }

class _ForumSearchPanel extends StatelessWidget {
  const _ForumSearchPanel({
    required this.controller,
    required this.mode,
    required this.onModeChanged,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final _ForumSearchMode mode;
  final ValueChanged<_ForumSearchMode> onModeChanged;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '搜索',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w900,
              ),
        ),
        const SizedBox(height: 14),
        SegmentedButton<_ForumSearchMode>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(
              value: _ForumSearchMode.posts,
              icon: Icon(Icons.article_outlined),
              label: Text('帖子'),
            ),
            ButtonSegment(
              value: _ForumSearchMode.users,
              icon: Icon(Icons.person_search_outlined),
              label: Text('用户'),
            ),
          ],
          selected: {mode},
          onSelectionChanged: (selection) {
            if (selection.isEmpty) return;
            onModeChanged(selection.first);
          },
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => onSubmit(),
                decoration: InputDecoration(
                  hintText:
                      mode == _ForumSearchMode.posts ? '搜索帖子关键词' : '搜索用户名',
                  prefixIcon: const Icon(Icons.search),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: '搜索',
              onPressed: onSubmit,
              icon: const Icon(Icons.search),
            ),
          ],
        ),
      ],
    );
  }
}

class _SectionBlock extends StatelessWidget {
  const _SectionBlock({
    required this.section,
    required this.repository,
  });

  final ForumSection section;
  final ForumRepository repository;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
      child: SurfaceCard(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
              color: AppPalette.surfaceSoft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          section.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppPalette.text,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppPalette.primarySoft,
                          borderRadius: AppRadii.chip,
                        ),
                        child: Text(
                          '${section.boards.length} 板块',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: AppPalette.primaryStrong,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (section.moderators?.isNotEmpty == true) ...[
                    const SizedBox(height: 4),
                    Text(
                      '分区版主：${section.moderators}',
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
            for (var index = 0; index < section.boards.length; index++) ...[
              if (index > 0)
                const Padding(
                  padding: EdgeInsets.only(left: 64),
                  child: Divider(height: 1),
                ),
              BoardCard(
                board: section.boards[index],
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => BoardScreen(
                      repository: repository,
                      board: section.boards[index],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
