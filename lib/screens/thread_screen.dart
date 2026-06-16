import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_theme.dart';
import '../core/url_tools.dart';
import '../models/forum_post.dart';
import '../models/forum_thread.dart';
import '../services/forum_repository.dart';
import '../widgets/async_state.dart';
import '../widgets/post_card.dart';
import '../widgets/surface_card.dart';
import 'login_screen.dart';
import 'public_profile_screen.dart';

class ThreadScreen extends StatefulWidget {
  const ThreadScreen({
    super.key,
    required this.repository,
    required this.thread,
    this.referer,
  });

  final ForumRepository repository;
  final ForumThread thread;
  final String? referer;

  @override
  State<ThreadScreen> createState() => _ThreadScreenState();
}

class _ThreadScreenState extends State<ThreadScreen> {
  final _controller = ScrollController();
  final _replyController = TextEditingController();
  final _replyFocusNode = FocusNode();
  final _posts = <ForumPost>[];
  String? _title;
  String? _nextPageUrl;
  ThreadAccessNotice? _accessNotice;
  ThreadPoll? _poll;
  int? _views;
  int? _replies;
  bool _loading = true;
  bool _loadingMore = false;
  bool _replying = false;
  bool _reversePosts = false;
  bool _showBackToTop = false;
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
    _replyController.dispose();
    _replyFocusNode.dispose();
    super.dispose();
  }

  Future<void> _loadFirstPage() async {
    setState(() {
      _loading = true;
      _error = null;
      _posts.clear();
      _nextPageUrl = null;
      _accessNotice = null;
      _poll = null;
      _title = widget.thread.title;
    });

    try {
      final detail = await widget.repository.fetchThread(
        widget.thread.url,
        referer: widget.referer,
      );
      if (!mounted) return;
      setState(() {
        _title = detail.title;
        _posts.addAll(detail.posts);
        _nextPageUrl = detail.nextPageUrl;
        _accessNotice = detail.accessNotice;
        _poll = detail.poll;
        _views = detail.views;
        _replies = detail.replies;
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
      final detail =
          await widget.repository.fetchThread(next, referer: widget.thread.url);
      final known = _posts.map((post) => post.id).toSet();
      if (!mounted) return;
      setState(() {
        _posts.addAll(detail.posts.where((post) => !known.contains(post.id)));
        _nextPageUrl = detail.nextPageUrl;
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
    if (position.pixels > position.maxScrollExtent - 800) {
      _loadMore();
    }
    final shouldShowBackToTop = position.pixels > 480;
    if (shouldShowBackToTop != _showBackToTop && mounted) {
      setState(() => _showBackToTop = shouldShowBackToTop);
    }
  }

  Future<void> _scrollToTop() async {
    if (!_controller.hasClients) return;
    await _controller.animateTo(
      0,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _scrollToReply() async {
    _replyFocusNode.requestFocus();
    await SystemChannels.textInput.invokeMethod<void>('TextInput.show');
    if (!_controller.hasClients) return;

    await _controller.animateTo(
      _controller.position.maxScrollExtent,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
    await Future<void>.delayed(const Duration(milliseconds: 260));
    if (!mounted || !_controller.hasClients) return;
    await _controller.animateTo(
      _controller.position.maxScrollExtent,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  Future<bool> _ensureLoggedIn() async {
    if (widget.repository.isLoggedIn) return true;
    final session = await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LoginScreen(repository: widget.repository),
      ),
    );
    return session != null;
  }

  Future<void> _submitReply() async {
    final message = _replyController.text.trim();
    if (message.isEmpty) {
      _showSnack('先写点内容再发送');
      return;
    }

    final loggedIn = await _ensureLoggedIn();
    if (!mounted || !loggedIn) return;

    setState(() => _replying = true);
    try {
      final result = await widget.repository.submitReply(
        threadUrl: widget.thread.url,
        referer: widget.referer,
        message: message,
      );
      if (!mounted) return;

      if (result.success) {
        _replyController.clear();
        _showSnack('回复已发送');
        await _loadFirstPage();
      } else {
        _showSnack(result.message ?? '回复发送失败');
      }
    } on ForumAuthException catch (error) {
      if (!mounted) return;
      _showSnack(error.message);
    } catch (error) {
      if (!mounted) return;
      _showSnack('回复发送失败：$error');
    } finally {
      if (mounted) setState(() => _replying = false);
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<bool> _openPostUrl(String rawUrl) async {
    final uri = resolvePcbetaUri(rawUrl, base: widget.thread.url);
    final threadId = pcbetaThreadIdFromUri(uri);
    if (isPcbetaForumUri(uri) && threadId != null) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ThreadScreen(
            repository: widget.repository,
            thread: ForumThread(
              id: threadId,
              title: '帖子',
              url: uri.toString(),
            ),
            referer: widget.thread.url,
          ),
        ),
      );
      return true;
    }

    if (isPcbetaUserSpaceUri(uri)) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PublicProfileScreen(
            repository: widget.repository,
            title: '作者主页',
            url: uri.toString(),
            referer: widget.thread.url,
          ),
        ),
      );
      return true;
    }

    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  List<Widget> _threadContentSlivers(List<ForumPost> visiblePosts) {
    final poll = _poll;
    return [
      if (poll != null)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
            child: _PollCard(poll: poll),
          ),
        ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              if (index.isOdd) return const SizedBox(height: 10);
              return PostCard(
                post: visiblePosts[index ~/ 2],
                onOpenUrl: _openPostUrl,
              );
            },
            childCount: visiblePosts.length * 2 - 1,
          ),
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final accessNotice = _accessNotice;
    final visiblePosts =
        _reversePosts ? _posts.reversed.toList(growable: false) : _posts;
    return Scaffold(
      bottomNavigationBar: accessNotice?.isPermissionDenied == true
          ? null
          : _ReplyComposer(
              controller: _replyController,
              focusNode: _replyFocusNode,
              submitting: _replying,
              onSubmit: _submitReply,
            ),
      floatingActionButton: _showBackToTop
          ? FloatingActionButton.small(
              tooltip: '回到顶部',
              onPressed: _scrollToTop,
              child: const Icon(Icons.keyboard_arrow_up),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _loadFirstPage,
        child: CustomScrollView(
          controller: _controller,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverAppBar(
              pinned: true,
              title: Text(
                _title ?? widget.thread.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              actions: [
                if (_posts.length > 1)
                  PopupMenuButton<bool>(
                    tooltip: '评论排序',
                    icon: const Icon(Icons.swap_vert),
                    initialValue: _reversePosts,
                    onSelected: (value) {
                      setState(() => _reversePosts = value);
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                        value: false,
                        child: Text('正序查看'),
                      ),
                      PopupMenuItem(
                        value: true,
                        child: Text('倒序查看'),
                      ),
                    ],
                  ),
                if (accessNotice?.isPermissionDenied != true)
                  IconButton(
                    tooltip: '回复',
                    onPressed: _scrollToReply,
                    icon: const Icon(Icons.reply_outlined),
                  ),
              ],
            ),
            if (!_loading && _error == null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    children: [
                      if (_views != null)
                        _Chip(
                            icon: Icons.visibility_outlined,
                            text: '$_views 查看'),
                      if (_replies != null)
                        _Chip(
                            icon: Icons.mode_comment_outlined,
                            text: '$_replies 回复'),
                    ],
                  ),
                ),
              ),
            if (_loading)
              const LoadingSliver(message: '正在加载帖子内容')
            else if (_error != null)
              ErrorSliver(
                message: '帖子内容加载失败\n$_error',
                onRetry: _loadFirstPage,
              )
            else if (_posts.isEmpty && accessNotice != null)
              _AccessNoticeSliver(notice: accessNotice)
            else if (_posts.isEmpty)
              const EmptySliver(message: '这个帖子暂时没有解析到正文')
            else
              ..._threadContentSlivers(visiblePosts),
            if (_loadingMore)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(
                      child: CircularProgressIndicator(strokeWidth: 2.5)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PollCard extends StatelessWidget {
  const _PollCard({required this.poll});

  final ThreadPoll poll;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = poll.hasVoted
        ? '投票结果'
        : poll.canVote
            ? (poll.multiple ? '多选投票' : '单选投票')
            : '投票';

    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
      color: AppPalette.primarySoft,
      borderColor: AppPalette.borderStrong,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(
                  color: AppPalette.surface,
                  borderRadius: AppRadii.card,
                ),
                child: const Icon(
                  Icons.how_to_vote_outlined,
                  size: 20,
                  color: AppPalette.primaryStrong,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: AppPalette.primaryStrong,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    if (poll.info.trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        poll.info,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppPalette.textMuted,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (var index = 0; index < poll.options.length; index++) ...[
            if (index > 0) const SizedBox(height: 8),
            _PollOptionRow(
              option: poll.options[index],
              multiple: poll.multiple,
              showChoiceIcon: poll.canVote && !poll.hasVoted,
            ),
          ],
        ],
      ),
    );
  }
}

class _PollOptionRow extends StatelessWidget {
  const _PollOptionRow({
    required this.option,
    required this.multiple,
    required this.showChoiceIcon,
  });

  final PollOption option;
  final bool multiple;
  final bool showChoiceIcon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final percent = option.percent;
    final progress = percent == null ? null : (percent / 100).clamp(0.0, 1.0);
    final color = _pollColor(option.colorValue);

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
      decoration: BoxDecoration(
        color: AppPalette.surface,
        borderRadius: AppRadii.card,
        border: Border.all(color: AppPalette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (showChoiceIcon) ...[
                Icon(
                  multiple
                      ? Icons.check_box_outline_blank
                      : Icons.radio_button_unchecked,
                  size: 18,
                  color: AppPalette.primaryStrong,
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  option.text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: AppPalette.text,
                    fontWeight: FontWeight.w800,
                    height: 1.28,
                  ),
                ),
              ),
              if (percent != null) ...[
                const SizedBox(width: 8),
                Text(
                  '${percent.toStringAsFixed(percent == percent.roundToDouble() ? 0 : 1)}%',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: AppPalette.primaryStrong,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ],
          ),
          if (progress != null) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: AppRadii.chip,
              child: LinearProgressIndicator(
                minHeight: 8,
                value: progress,
                backgroundColor: AppPalette.surfaceSoft,
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
          ],
          if (option.votes != null) ...[
            const SizedBox(height: 5),
            Text(
              '${option.votes} 票',
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppPalette.textMuted,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

Color _pollColor(int? value) {
  if (value == null) return AppPalette.primary;
  final color = Color(value);
  return color.a == 0 ? color.withAlpha(255) : color;
}

class _ReplyComposer extends StatelessWidget {
  const _ReplyComposer({
    required this.controller,
    required this.focusNode,
    required this.submitting,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool submitting;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppPalette.surface,
        border: Border(top: BorderSide(color: AppPalette.border)),
      ),
      child: SafeArea(
        minimum: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                enabled: !submitting,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.newline,
                decoration: InputDecoration(
                  hintText: '写回复...',
                  isDense: true,
                  fillColor: AppPalette.surfaceSoft,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: '发送回复',
              onPressed: submitting ? null : onSubmit,
              icon: submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccessNoticeSliver extends StatelessWidget {
  const _AccessNoticeSliver({required this.notice});

  final ThreadAccessNotice notice;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = notice.isPermissionDenied ? '权限不足' : notice.title;

    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Material(
            color: AppPalette.surface,
            shape: const RoundedRectangleBorder(
              borderRadius: AppRadii.card,
              side: BorderSide(color: AppPalette.border),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: const BoxDecoration(
                      color: AppPalette.primarySoft,
                      borderRadius: AppRadii.card,
                    ),
                    child: const Icon(
                      Icons.lock_outline,
                      color: AppPalette.primaryStrong,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: AppPalette.text,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    notice.message,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppPalette.textMuted,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Chip(
      avatar: Icon(icon, size: 16),
      label: Text(text),
      visualDensity: VisualDensity.compact,
      side: const BorderSide(color: AppPalette.border),
      backgroundColor: AppPalette.surface,
      labelStyle: TextStyle(
        color: colors.primary,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}
