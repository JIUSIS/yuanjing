import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/url_tools.dart';
import '../models/account_overview.dart';
import '../models/account_page.dart';
import '../models/forum_board.dart';
import '../models/forum_thread.dart';
import '../models/public_profile.dart';
import '../services/forum_repository.dart';
import '../widgets/async_state.dart';
import '../widgets/surface_card.dart';
import '../widgets/user_avatar.dart';
import 'account_page_screen.dart';
import 'board_screen.dart';
import 'thread_screen.dart';

class PublicProfileScreen extends StatefulWidget {
  const PublicProfileScreen({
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
  State<PublicProfileScreen> createState() => _PublicProfileScreenState();
}

class _PublicProfileScreenState extends State<PublicProfileScreen> {
  PublicProfile? _profile;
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
      final profile = await widget.repository.fetchPublicProfile(
        widget.url,
        referer: widget.referer,
      );
      if (!mounted) return;
      setState(() {
        _profile = profile;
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
    final rawUrl = item.url;
    if (rawUrl == null || rawUrl.trim().isEmpty) return;

    final base = _profile?.url ?? widget.url;
    final uri = resolvePcbetaUri(rawUrl, base: base);
    final threadId = pcbetaThreadIdFromUri(uri);
    if (isPcbetaForumUri(uri) && threadId != null) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ThreadScreen(
            repository: widget.repository,
            thread: ForumThread(
              id: threadId,
              title: item.title,
              url: uri.toString(),
            ),
            referer: base,
          ),
        ),
      );
      return;
    }

    if (isPcbetaUserSpaceUri(uri)) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PublicProfileScreen(
            repository: widget.repository,
            title: item.title,
            url: uri.toString(),
            referer: base,
          ),
        ),
      );
      return;
    }

    if (_looksLikeBoardUrl(uri.toString())) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => BoardScreen(
            repository: widget.repository,
            board: ForumBoard(name: item.title, url: uri.toString()),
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
          url: uri.toString(),
          referer: base,
          publicPage: true,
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
    final profile = _profile;
    final title = profile?.username ?? widget.title ?? '作者主页';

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
              const LoadingSliver(message: '正在加载作者主页')
            else if (_error != null)
              ErrorSliver(
                message: '作者主页加载失败\n$_error',
                onRetry: _load,
              )
            else if (profile == null)
              const EmptySliver(message: '暂时没有解析到作者资料')
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 22),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    _ProfileHeader(profile: profile),
                    if (profile.stats.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _FieldGridPanel(
                        title: '空间统计',
                        icon: Icons.query_stats_outlined,
                        fields: profile.stats,
                      ),
                    ],
                    if (profile.profileFields.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _FieldListPanel(
                        title: '个人资料',
                        icon: Icons.badge_outlined,
                        fields: profile.profileFields,
                      ),
                    ],
                    if (profile.actions.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _ActionPanel(actions: profile.actions, onOpen: _open),
                    ],
                    if (profile.recentThreads.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _ThreadPanel(
                        threads: profile.recentThreads,
                        onOpen: _open,
                      ),
                    ],
                  ]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.profile});

  final PublicProfile profile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Row(
        children: [
          UserAvatar(url: profile.avatarUrl, size: 62),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.username,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: AppPalette.text,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 5),
                Wrap(
                  spacing: 8,
                  runSpacing: 5,
                  children: [
                    if (profile.uid?.isNotEmpty == true)
                      _MiniChip(icon: Icons.tag, text: 'UID ${profile.uid}'),
                    if (profile.visitCount != null)
                      _MiniChip(
                        icon: Icons.visibility_outlined,
                        text: '${profile.visitCount} 人来访',
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FieldGridPanel extends StatelessWidget {
  const _FieldGridPanel({
    required this.title,
    required this.icon,
    required this.fields,
  });

  final String title;
  final IconData icon;
  final List<AccountField> fields;

  @override
  Widget build(BuildContext context) {
    return _PanelShell(
      title: title,
      icon: icon,
      child: GridView.builder(
        padding: EdgeInsets.zero,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: fields.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          childAspectRatio: 1.45,
        ),
        itemBuilder: (context, index) {
          final field = fields[index];
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            decoration: BoxDecoration(
              color: AppPalette.surfaceSoft,
              borderRadius: AppRadii.card,
              border: Border.all(color: AppPalette.border),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  field.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppPalette.textMuted,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  field.value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: AppPalette.text,
                        fontWeight: FontWeight.w900,
                      ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _FieldListPanel extends StatelessWidget {
  const _FieldListPanel({
    required this.title,
    required this.icon,
    required this.fields,
  });

  final String title;
  final IconData icon;
  final List<AccountField> fields;

  @override
  Widget build(BuildContext context) {
    return _PanelShell(
      title: title,
      icon: icon,
      child: Column(
        children: [
          for (var index = 0; index < fields.length; index++) ...[
            _FieldRow(field: fields[index]),
            if (index != fields.length - 1)
              const Divider(height: 1, indent: 82),
          ],
        ],
      ),
    );
  }
}

class _FieldRow extends StatelessWidget {
  const _FieldRow({required this.field});

  final AccountField field;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 72,
            child: Text(
              field.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppPalette.textMuted,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              field.value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppPalette.text,
                fontWeight: FontWeight.w700,
                height: 1.25,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionPanel extends StatelessWidget {
  const _ActionPanel({
    required this.actions,
    required this.onOpen,
  });

  final List<AccountPageItem> actions;
  final ValueChanged<AccountPageItem> onOpen;

  @override
  Widget build(BuildContext context) {
    return _PanelShell(
      title: '主页入口',
      icon: Icons.open_in_new,
      child: Column(
        children: [
          for (var index = 0; index < actions.length; index++) ...[
            _ActionRow(
              item: actions[index],
              onTap: () => onOpen(actions[index]),
            ),
            if (index != actions.length - 1) const Divider(height: 1),
          ],
        ],
      ),
    );
  }
}

class _ThreadPanel extends StatelessWidget {
  const _ThreadPanel({
    required this.threads,
    required this.onOpen,
  });

  final List<AccountPageItem> threads;
  final ValueChanged<AccountPageItem> onOpen;

  @override
  Widget build(BuildContext context) {
    return _PanelShell(
      title: '最近主题',
      icon: Icons.article_outlined,
      child: Column(
        children: [
          for (var index = 0; index < threads.length; index++) ...[
            _ActionRow(
              item: threads[index],
              icon: Icons.forum_outlined,
              onTap: () => onOpen(threads[index]),
            ),
            if (index != threads.length - 1) const Divider(height: 1),
          ],
        ],
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.item,
    required this.onTap,
    this.icon = Icons.chevron_right,
  });

  final AccountPageItem item;
  final VoidCallback onTap;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Container(
        width: 34,
        height: 34,
        decoration: const BoxDecoration(
          color: AppPalette.primarySoft,
          borderRadius: AppRadii.card,
        ),
        child: Icon(icon, size: 18, color: AppPalette.primaryStrong),
      ),
      title: Text(
        item.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppPalette.text,
              fontWeight: FontWeight.w800,
            ),
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}

class _PanelShell extends StatelessWidget {
  const _PanelShell({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 19, color: AppPalette.primaryStrong),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: AppPalette.text,
                        fontWeight: FontWeight.w900,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _MiniChip extends StatelessWidget {
  const _MiniChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: const BoxDecoration(
        color: AppPalette.primarySoft,
        borderRadius: AppRadii.chip,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppPalette.primaryStrong),
          const SizedBox(width: 4),
          Text(
            text,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: AppPalette.primaryStrong,
                  fontWeight: FontWeight.w800,
                ),
          ),
        ],
      ),
    );
  }
}
