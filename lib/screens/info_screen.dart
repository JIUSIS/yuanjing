import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/constants.dart';
import '../models/auth_session.dart';
import '../models/forum_thread.dart';
import '../models/info_center.dart';
import '../services/forum_repository.dart';
import '../widgets/async_state.dart';
import '../widgets/surface_card.dart';
import 'account_page_screen.dart';
import 'login_screen.dart';
import 'pm_compose_screen.dart';
import 'pm_conversation_screen.dart';
import 'thread_screen.dart';

class InfoScreen extends StatefulWidget {
  const InfoScreen({super.key, required this.repository});

  final ForumRepository repository;

  @override
  State<InfoScreen> createState() => _InfoScreenState();
}

class _InfoScreenState extends State<InfoScreen> {
  final _controller = ScrollController();
  final _items = <InfoItem>[];
  List<InfoCategory> _categories = _defaultCategories;
  AuthSession? _session;
  String _selectedCategoryId = 'all';
  String _selectedPmTabId = 'private';
  String _currentUrl = PcbetaUrls.notice;
  String? _nextPageUrl;
  bool _loading = true;
  bool _loadingMore = false;
  Object? _error;

  static const _defaultCategories = [
    InfoCategory(id: 'pm', title: '消息', url: PcbetaUrls.pm),
    InfoCategory(id: 'all', title: '全部提醒', url: PcbetaUrls.notice),
    InfoCategory(
      id: 'mypost',
      title: '我的帖子',
      url: 'https://i.pcbeta.com/home.php?mod=space&do=notice&view=mypost',
    ),
    InfoCategory(
      id: 'interactive',
      title: '坛友互动',
      url: 'https://i.pcbeta.com/home.php?mod=space&do=notice&view=interactive',
    ),
    InfoCategory(
      id: 'system',
      title: '系统提醒',
      url: 'https://i.pcbeta.com/home.php?mod=space&do=notice&view=system',
    ),
    InfoCategory(
      id: 'app',
      title: '应用提醒',
      url: 'https://i.pcbeta.com/home.php?mod=space&do=notice&view=app',
    ),
  ];

  static const _pmTabs = [
    _PmTab(
      id: 'public',
      title: '公共消息',
      url: PcbetaUrls.pmPublic,
      icon: Icons.campaign_outlined,
    ),
    _PmTab(
      id: 'private',
      title: '私人消息',
      url: PcbetaUrls.pmPrivate,
      icon: Icons.inbox_outlined,
    ),
    _PmTab(
      id: 'compose',
      title: '发送消息',
      url: PcbetaUrls.pmCompose,
      icon: Icons.edit_square,
    ),
  ];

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

  InfoCategory get _selectedCategory {
    return _categories.firstWhere(
      (category) => category.id == _selectedCategoryId,
      orElse: () => _defaultCategories[1],
    );
  }

  _PmTab get _selectedPmTab {
    return _pmTabs.firstWhere(
      (tab) => tab.id == _selectedPmTabId,
      orElse: () => _pmTabs.first,
    );
  }

  Future<void> _loadFirstPage({InfoCategory? category, _PmTab? pmTab}) async {
    final target = category ?? _selectedCategory;
    final targetPmTab = pmTab ?? _selectedPmTab;
    final targetUrl = target.id == 'pm' ? targetPmTab.url : target.url;
    setState(() {
      _selectedCategoryId = target.id;
      if (target.id == 'pm') {
        _selectedPmTabId = targetPmTab.id;
      }
      _currentUrl = targetUrl;
      _loading = true;
      _loadingMore = false;
      _error = null;
      _nextPageUrl = null;
      _items.clear();
    });

    try {
      final session =
          widget.repository.session ?? await widget.repository.refreshSession();
      if (!mounted) return;
      if (session == null) {
        setState(() {
          _session = null;
          _loading = false;
        });
        return;
      }

      final page = await widget.repository.fetchInfoPage(targetUrl);
      if (!mounted) return;
      setState(() {
        _session = session;
        _categories =
            page.categories.isEmpty ? _defaultCategories : page.categories;
        _currentUrl = page.url;
        _nextPageUrl = page.nextPageUrl;
        _items.addAll(page.items);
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
    if (next == null || _loading || _loadingMore || _session == null) return;
    setState(() => _loadingMore = true);

    try {
      final page = await widget.repository.fetchInfoPage(
        next,
        referer: _currentUrl,
      );
      final known = _items.map((item) => item.id).toSet();
      if (!mounted) return;
      setState(() {
        _items.addAll(page.items.where((item) => !known.contains(item.id)));
        _currentUrl = page.url;
        _nextPageUrl = page.nextPageUrl;
        _loadingMore = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingMore = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('下一页加载失败')));
    }
  }

  void _onScroll() {
    if (!_controller.hasClients) return;
    final position = _controller.position;
    if (position.pixels > position.maxScrollExtent - 640) {
      _loadMore();
    }
  }

  Future<void> _openLogin() async {
    final session = await Navigator.of(context).push<AuthSession>(
      MaterialPageRoute(
        builder: (_) => LoginScreen(repository: widget.repository),
      ),
    );
    if (!mounted || session == null) return;
    await _loadFirstPage();
  }

  Future<void> _selectPmTab(_PmTab tab) async {
    if (tab.id == 'compose') {
      final result = await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PmComposeScreen(
            repository: widget.repository,
            referer: _currentUrl,
          ),
        ),
      );
      if (!mounted) return;
      if (result != null) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(content: Text('消息已发送')));
        await _loadFirstPage(category: _selectedCategory);
      }
      return;
    }

    final pmCategory = _categories.firstWhere(
      (category) => category.id == 'pm',
      orElse: () => _defaultCategories.first,
    );
    await _loadFirstPage(category: pmCategory, pmTab: tab);
  }

  void _openItem(InfoItem item) {
    final url = item.viewUrl ?? item.targetUrl ?? item.actorUrl;
    if (url == null || url.trim().isEmpty) return;

    if (_isPmConversationUrl(url)) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PmConversationScreen(
            repository: widget.repository,
            url: url,
            title: item.actor ?? item.summary,
            referer: _currentUrl,
          ),
        ),
      );
      return;
    }

    final threadId = _threadIdFromUrl(url);
    if (threadId != null) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ThreadScreen(
            repository: widget.repository,
            thread: ForumThread(
              id: threadId,
              title: item.targetTitle ?? item.summary,
              url: url,
            ),
            referer: _currentUrl,
          ),
        ),
      );
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AccountPageScreen(
          repository: widget.repository,
          title: item.targetTitle ?? item.actor ?? '信息详情',
          url: url,
          referer: _currentUrl,
        ),
      ),
    );
  }

  bool _isPmConversationUrl(String url) {
    final normalized = url.replaceAll('&amp;', '&');
    final uri = Uri.tryParse(normalized);
    if (uri != null &&
        uri.queryParameters['do'] == 'pm' &&
        uri.queryParameters['subop'] == 'view') {
      return true;
    }
    return normalized.contains('do=pm') && normalized.contains('subop=view');
  }

  String get _emptyMessageTitle {
    if (_selectedCategoryId == 'pm') return _selectedPmTab.title;
    return _selectedCategory.title;
  }

  String? _threadIdFromUrl(String url) {
    final uri = Uri.tryParse(url);
    final queryId = uri?.queryParameters['tid'] ?? uri?.queryParameters['ptid'];
    if (queryId != null && RegExp(r'^\d+$').hasMatch(queryId)) {
      return queryId;
    }
    return RegExp(r'(?:viewthread-|[?&](?:tid|ptid)=)(\d+)')
        .firstMatch(url)
        ?.group(1);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () => _loadFirstPage(),
        child: CustomScrollView(
          controller: _controller,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverAppBar(
              pinned: true,
              title: const Text('信息'),
            ),
            SliverToBoxAdapter(
              child: _CategoryBar(
                categories: _categories,
                selectedId: _selectedCategoryId,
                onSelected: (category) => _loadFirstPage(category: category),
              ),
            ),
            if (_selectedCategoryId == 'pm')
              SliverToBoxAdapter(
                child: _PmTabBar(
                  tabs: _pmTabs,
                  selectedId: _selectedPmTabId,
                  onSelected: _selectPmTab,
                ),
              ),
            if (_loading)
              const LoadingSliver(message: '正在加载信息')
            else if (_session == null)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _LoginRequiredPanel(onLogin: _openLogin),
              )
            else if (_error != null)
              ErrorSliver(
                message: '信息加载失败\n$_error',
                onRetry: _loadFirstPage,
              )
            else if (_items.isEmpty)
              EmptySliver(message: '$_emptyMessageTitle暂时没有内容')
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 20),
                sliver: SliverList.builder(
                  itemCount: _items.length + 1,
                  itemBuilder: (context, index) {
                    if (index == _items.length) {
                      return _LoadMoreFooter(
                        hasMore: _nextPageUrl != null,
                        loading: _loadingMore,
                        onLoadMore: _loadMore,
                      );
                    }
                    return Padding(
                      padding: EdgeInsets.only(
                        bottom: index == _items.length - 1 ? 10 : 8,
                      ),
                      child: _InfoTile(
                        item: _items[index],
                        onTap: () => _openItem(_items[index]),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CategoryBar extends StatelessWidget {
  const _CategoryBar({
    required this.categories,
    required this.selectedId,
    required this.onSelected,
  });

  final List<InfoCategory> categories;
  final String selectedId;
  final ValueChanged<InfoCategory> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        scrollDirection: Axis.horizontal,
        itemCount: categories.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final category = categories[index];
          final selected = category.id == selectedId;
          return ChoiceChip(
            selected: selected,
            label: Text(category.title),
            avatar: Icon(_categoryIcon(category.id), size: 18),
            onSelected: (_) => onSelected(category),
            labelStyle: TextStyle(
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              color: selected ? AppPalette.primaryStrong : AppPalette.text,
            ),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: VisualDensity.compact,
          );
        },
      ),
    );
  }

  IconData _categoryIcon(String id) {
    return switch (id) {
      'pm' => Icons.mail_outline,
      'mypost' => Icons.article_outlined,
      'interactive' => Icons.people_alt_outlined,
      'system' => Icons.admin_panel_settings_outlined,
      'app' => Icons.apps_outlined,
      _ => Icons.notifications_none,
    };
  }
}

class _PmTab {
  const _PmTab({
    required this.id,
    required this.title,
    required this.url,
    required this.icon,
  });

  final String id;
  final String title;
  final String url;
  final IconData icon;
}

class _PmTabBar extends StatelessWidget {
  const _PmTabBar({
    required this.tabs,
    required this.selectedId,
    required this.onSelected,
  });

  final List<_PmTab> tabs;
  final String selectedId;
  final ValueChanged<_PmTab> onSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Material(
        color: AppPalette.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadii.card,
          side: BorderSide(color: AppPalette.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(
          children: [
            for (var index = 0; index < tabs.length; index++) ...[
              if (index > 0)
                const SizedBox(
                  height: 42,
                  child: VerticalDivider(width: 1),
                ),
              Expanded(
                child: _PmTabButton(
                  tab: tabs[index],
                  selected: tabs[index].id == selectedId,
                  onTap: () => onSelected(tabs[index]),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PmTabButton extends StatelessWidget {
  const _PmTabButton({
    required this.tab,
    required this.selected,
    required this.onTap,
  });

  final _PmTab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        color: selected ? AppPalette.primarySoft : AppPalette.surface,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              tab.icon,
              size: 18,
              color: selected ? AppPalette.primaryStrong : AppPalette.textMuted,
            ),
            const SizedBox(height: 2),
            Text(
              tab.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: selected
                        ? AppPalette.primaryStrong
                        : AppPalette.textMuted,
                    fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({required this.item, required this.onTap});

  final InfoItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final title = item.actor ?? _fallbackTitle(item.iconHint);
    final canOpen =
        item.viewUrl != null || item.targetUrl != null || item.actorUrl != null;

    return SurfaceCard(
      onTap: canOpen ? onTap : null,
      padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _InfoAvatar(url: item.avatarUrl, iconHint: item.iconHint),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: AppPalette.text,
                        ),
                      ),
                    ),
                    if (item.time.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Text(
                        item.time,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: AppPalette.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  item.summary,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: AppPalette.text,
                    height: 1.28,
                  ),
                ),
                if (item.targetTitle?.isNotEmpty == true) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppPalette.surfaceSoft,
                      borderRadius: AppRadii.chip,
                      border: Border.all(color: AppPalette.border),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.chat_bubble_outline,
                          size: 16,
                          color: colors.primary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            item.targetTitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          Icon(
            Icons.chevron_right,
            size: 20,
            color: canOpen ? AppPalette.textMuted : Colors.transparent,
          ),
        ],
      ),
    );
  }

  String _fallbackTitle(String? hint) {
    return switch (hint) {
      'pm' => '站内消息',
      'system' => '系统提醒',
      'interactive' => '坛友互动',
      'app' => '应用提醒',
      'post' => '帖子提醒',
      'review' => '审核提醒',
      _ => '提醒',
    };
  }
}

class _InfoAvatar extends StatelessWidget {
  const _InfoAvatar({required this.url, required this.iconHint});

  final String? url;
  final String? iconHint;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final canLoadImage = url != null && !url!.toLowerCase().endsWith('.svg');

    return Container(
      width: 42,
      height: 42,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: _backgroundColor(iconHint),
        borderRadius: AppRadii.card,
        border: Border.all(color: AppPalette.border),
      ),
      child: canLoadImage
          ? CachedNetworkImage(
              imageUrl: url!,
              fit: BoxFit.cover,
              errorWidget: (_, __, ___) => _FallbackInfoIcon(
                icon: _iconFor(iconHint),
                color: colors.onPrimaryContainer,
              ),
            )
          : _FallbackInfoIcon(
              icon: _iconFor(iconHint),
              color: colors.onPrimaryContainer,
            ),
    );
  }

  Color _backgroundColor(String? hint) {
    return switch (hint) {
      'pm' => AppPalette.primarySoft,
      'system' => const Color(0xFFFFF2D8),
      'interactive' => const Color(0xFFE8F4FF),
      'app' => const Color(0xFFE8F7EE),
      'post' => AppPalette.primarySoft,
      'review' => const Color(0xFFFFF1E6),
      _ => AppPalette.surfaceSoft,
    };
  }

  IconData _iconFor(String? hint) {
    return switch (hint) {
      'pm' => Icons.mail_outline,
      'system' => Icons.admin_panel_settings_outlined,
      'interactive' => Icons.people_alt_outlined,
      'app' => Icons.apps_outlined,
      'post' => Icons.forum_outlined,
      'review' => Icons.fact_check_outlined,
      _ => Icons.notifications_none,
    };
  }
}

class _FallbackInfoIcon extends StatelessWidget {
  const _FallbackInfoIcon({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Icon(icon, size: 21, color: color);
  }
}

class _LoadMoreFooter extends StatelessWidget {
  const _LoadMoreFooter({
    required this.hasMore,
    required this.loading,
    required this.onLoadMore,
  });

  final bool hasMore;
  final bool loading;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    if (!hasMore && !loading) return const SizedBox(height: 6);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Center(
        child: loading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.4),
              )
            : TextButton.icon(
                onPressed: onLoadMore,
                icon: const Icon(Icons.keyboard_arrow_down),
                label: const Text('加载更多'),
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
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: SurfaceCard(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: const BoxDecoration(
                  color: AppPalette.primarySoft,
                  borderRadius: AppRadii.card,
                ),
                child:
                    Icon(Icons.inbox_outlined, size: 30, color: colors.primary),
              ),
              const SizedBox(height: 12),
              Text(
                '登录后查看信息',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 6),
              Text(
                '消息、回帖、互动和系统提醒都会放在这里。',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppPalette.textMuted,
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
      ),
    );
  }
}
