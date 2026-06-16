import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_theme.dart';
import '../core/url_tools.dart';
import '../models/forum_thread.dart';
import '../models/private_message.dart';
import '../services/forum_repository.dart';
import '../widgets/async_state.dart';
import '../widgets/surface_card.dart';
import '../widgets/user_avatar.dart';
import 'public_profile_screen.dart';
import 'thread_screen.dart';

class PmConversationScreen extends StatefulWidget {
  const PmConversationScreen({
    super.key,
    required this.repository,
    required this.url,
    this.title,
    this.referer,
  });

  final ForumRepository repository;
  final String url;
  final String? title;
  final String? referer;

  @override
  State<PmConversationScreen> createState() => _PmConversationScreenState();
}

class _PmConversationScreenState extends State<PmConversationScreen> {
  final _controller = ScrollController();
  final _replyController = TextEditingController();
  final _replyFocusNode = FocusNode();

  PrivateMessageThread? _thread;
  bool _loading = true;
  bool _submitting = false;
  bool _showBackToTop = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    _replyController.dispose();
    _replyFocusNode.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final thread = await widget.repository.fetchPrivateMessageThread(
        widget.url,
        referer: widget.referer,
      );
      if (!mounted) return;
      setState(() {
        _thread = thread;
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

  void _onScroll() {
    if (!_controller.hasClients) return;
    final show = _controller.position.pixels > 480;
    if (show != _showBackToTop && mounted) {
      setState(() => _showBackToTop = show);
    }
  }

  Future<void> _scrollToTop() async {
    if (!_controller.hasClients) return;
    await _controller.animateTo(
      0,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _focusReply() async {
    _replyFocusNode.requestFocus();
    await SystemChannels.textInput.invokeMethod<void>('TextInput.show');
  }

  Future<void> _submitReply() async {
    final form = _thread?.replyForm;
    final message = _replyController.text.trim();
    if (form == null) {
      _showSnack('这个会话暂时没有可用回复表单');
      return;
    }
    if (message.isEmpty) {
      _showSnack('先写点内容再发送');
      return;
    }

    setState(() => _submitting = true);
    try {
      final result = await widget.repository.submitPrivateMessageReply(
        form: form,
        message: message,
      );
      if (!mounted) return;
      if (result.success) {
        _replyController.clear();
        _showSnack('消息已发送');
        await _load();
      } else {
        _showSnack(result.message ?? '消息发送失败');
      }
    } catch (error) {
      if (!mounted) return;
      _showSnack('消息发送失败：$error');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<bool> _openUrl(String rawUrl) async {
    final uri = resolvePcbetaUri(rawUrl, base: _thread?.url ?? widget.url);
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
            referer: _thread?.url ?? widget.url,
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
            referer: _thread?.url ?? widget.url,
          ),
        ),
      );
      return true;
    }

    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final thread = _thread;
    final title = thread?.title ?? widget.title ?? '私信';

    return Scaffold(
      bottomNavigationBar: thread?.replyForm == null
          ? null
          : _PmReplyComposer(
              controller: _replyController,
              focusNode: _replyFocusNode,
              submitting: _submitting,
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
        onRefresh: _load,
        child: CustomScrollView(
          controller: _controller,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverAppBar(
              pinned: true,
              title: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              actions: [
                if (thread?.replyForm != null)
                  IconButton(
                    tooltip: '回复',
                    onPressed: _focusReply,
                    icon: const Icon(Icons.reply_outlined),
                  ),
              ],
            ),
            if (_loading)
              const LoadingSliver(message: '正在加载私信')
            else if (_error != null)
              ErrorSliver(
                message: '私信加载失败\n$_error',
                onRetry: _load,
              )
            else if (thread == null || thread.messages.isEmpty)
              const EmptySliver(message: '这个会话暂时没有解析到消息')
            else ...[
              SliverToBoxAdapter(
                child: _PmConversationHeader(thread: thread),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 18),
                sliver: SliverList.builder(
                  itemCount: thread.messages.length,
                  itemBuilder: (context, index) {
                    return Padding(
                      padding: EdgeInsets.only(
                        bottom: index == thread.messages.length - 1 ? 0 : 10,
                      ),
                      child: _PmMessageCard(
                        message: thread.messages[index],
                        onOpenUrl: _openUrl,
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PmConversationHeader extends StatelessWidget {
  const _PmConversationHeader({required this.thread});

  final PrivateMessageThread thread;

  @override
  Widget build(BuildContext context) {
    final count = thread.messageCount;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      child: SurfaceCard(
        color: AppPalette.primarySoft,
        borderColor: AppPalette.borderStrong,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(
          children: [
            const Icon(Icons.mark_chat_unread_outlined),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                count == null
                    ? (thread.participantName ?? '私信会话')
                    : '共 $count 条交谈记录',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: AppPalette.primaryStrong,
                      fontWeight: FontWeight.w900,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PmMessageCard extends StatelessWidget {
  const _PmMessageCard({
    required this.message,
    required this.onOpenUrl,
  });

  final PrivateMessageEntry message;
  final Future<bool> Function(String url) onOpenUrl;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UserAvatar(url: message.avatarUrl, size: 42),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        message.author,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: AppPalette.text,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    if (message.time?.isNotEmpty == true)
                      Text(
                        message.time!,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: AppPalette.textMuted,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                HtmlWidget(
                  message.html,
                  customStylesBuilder: _pmHtmlStyles,
                  onTapUrl: onOpenUrl,
                  textStyle: theme.textTheme.bodyMedium?.copyWith(
                    color: AppPalette.text,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PmReplyComposer extends StatelessWidget {
  const _PmReplyComposer({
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
                decoration: const InputDecoration(
                  hintText: '写私信...',
                  isDense: true,
                  fillColor: AppPalette.surfaceSoft,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: '发送私信',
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

StylesMap? _pmHtmlStyles(element) {
  if (element.localName == 'a') {
    return const {
      'color': '#155F98',
      'text-decoration': 'none',
    };
  }
  if (element.localName == 'span' ||
      element.localName == 'p' ||
      element.localName == 'div') {
    return const {'color': '#172033'};
  }
  return null;
}
