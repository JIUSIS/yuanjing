import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/account_page.dart';
import '../models/forum_board.dart';
import '../models/forum_thread.dart';
import '../services/forum_repository.dart';
import '../widgets/async_state.dart';
import '../widgets/surface_card.dart';
import 'board_screen.dart';
import 'thread_screen.dart';

class AccountPageScreen extends StatefulWidget {
  const AccountPageScreen({
    super.key,
    required this.repository,
    required this.title,
    required this.url,
    this.referer,
    this.publicPage = false,
  });

  final ForumRepository repository;
  final String title;
  final String url;
  final String? referer;
  final bool publicPage;

  @override
  State<AccountPageScreen> createState() => _AccountPageScreenState();
}

class _AccountPageScreenState extends State<AccountPageScreen> {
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
      final page = widget.publicPage
          ? await widget.repository.fetchPublicPage(
              widget.url,
              referer: widget.referer,
            )
          : await widget.repository.fetchAccountPage(
              widget.url,
              referer: widget.referer,
            );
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

  void _open(AccountPageItem item) {
    final url = item.url;
    if (url == null || url.isEmpty) return;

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
            referer: _page?.url ?? widget.url,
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
          referer: _page?.url ?? widget.url,
          publicPage: widget.publicPage,
        ),
      ),
    );
  }

  bool _looksLikeBoardUrl(String url) {
    return url.contains('mod=forumdisplay') ||
        RegExp(r'forum-[A-Za-z0-9_]+-\d+\.html').hasMatch(url);
  }

  @override
  Widget build(BuildContext context) {
    final title = _page?.title.isNotEmpty == true ? _page!.title : widget.title;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverAppBar(
              pinned: true,
              title: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (_loading)
              const LoadingSliver(message: '正在加载页面')
            else if (_error != null)
              ErrorSliver(
                message: '页面加载失败\n$_error',
                onRetry: _load,
              )
            else if (_page == null || _page!.items.isEmpty)
              const EmptySliver(message: '这个页面暂时没有解析到列表内容')
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 20),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      if (index.isOdd) return const SizedBox(height: 8);
                      final item = _page!.items[index ~/ 2];
                      return SurfaceCard(
                        onTap: item.url == null ? null : () => _open(item),
                        child: ListTile(
                          leading: Container(
                            width: 36,
                            height: 36,
                            decoration: const BoxDecoration(
                              color: AppPalette.primarySoft,
                              borderRadius: AppRadii.card,
                            ),
                            child: const Icon(
                              Icons.article_outlined,
                              size: 20,
                              color: AppPalette.primaryStrong,
                            ),
                          ),
                          title: Text(
                            item.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          subtitle: item.subtitle == null
                              ? null
                              : Text(
                                  item.subtitle!,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                          trailing: item.url == null
                              ? null
                              : const Icon(Icons.chevron_right),
                        ),
                      );
                    },
                    childCount: _page!.items.length * 2 - 1,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
