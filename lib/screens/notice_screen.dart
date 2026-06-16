import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../models/account_page.dart';
import '../models/auth_session.dart';
import '../services/forum_repository.dart';
import '../widgets/async_state.dart';
import 'account_page_screen.dart';
import 'login_screen.dart';

class NoticeScreen extends StatefulWidget {
  const NoticeScreen({super.key, required this.repository});

  final ForumRepository repository;

  @override
  State<NoticeScreen> createState() => _NoticeScreenState();
}

class _NoticeScreenState extends State<NoticeScreen> {
  AccountPage? _page;
  AuthSession? _session;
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
      final session =
          widget.repository.session ?? await widget.repository.refreshSession();
      if (!mounted) return;
      if (session == null) {
        setState(() {
          _session = null;
          _page = null;
          _loading = false;
        });
        return;
      }

      final page = await widget.repository.fetchAccountPage(PcbetaUrls.notice);
      if (!mounted) return;
      setState(() {
        _session = session;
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

  Future<void> _openLogin() async {
    final session = await Navigator.of(context).push<AuthSession>(
      MaterialPageRoute(
        builder: (_) => LoginScreen(repository: widget.repository),
      ),
    );
    if (!mounted || session == null) return;
    await _load();
  }

  void _open(AccountPageItem item) {
    final url = item.url;
    if (url == null || url.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AccountPageScreen(
          repository: widget.repository,
          title: item.title,
          url: url,
          referer: _page?.url ?? PcbetaUrls.notice,
        ),
      ),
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
            SliverAppBar.large(
              title: const Text('提醒'),
            ),
            if (_loading)
              const LoadingSliver(message: '正在加载提醒')
            else if (_session == null)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _LoginRequiredPanel(onLogin: _openLogin),
              )
            else if (_error != null)
              ErrorSliver(
                message: '提醒加载失败\n$_error',
                onRetry: _load,
              )
            else if (_page == null || _page!.items.isEmpty)
              const EmptySliver(message: '暂时没有解析到提醒内容')
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      if (index.isOdd) return const SizedBox(height: 8);
                      final item = _page!.items[index ~/ 2];
                      return Card(
                        child: ListTile(
                          leading: const Icon(Icons.notifications_none),
                          title: Text(
                            item.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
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
                          onTap: item.url == null ? null : () => _open(item),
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

class _LoginRequiredPanel extends StatelessWidget {
  const _LoginRequiredPanel({required this.onLogin});

  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.notifications_none,
              size: 44,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 12),
            Text(
              '登录后查看提醒',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              '回复、互动和系统消息都会放在这里。',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.black54,
                  ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onLogin,
              icon: const Icon(Icons.login),
              label: const Text('登录'),
            ),
          ],
        ),
      ),
    );
  }
}
