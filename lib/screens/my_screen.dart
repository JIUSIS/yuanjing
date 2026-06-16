import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/account_overview.dart';
import '../models/auth_session.dart';
import '../services/forum_repository.dart';
import '../widgets/async_state.dart';
import '../widgets/surface_card.dart';
import '../widgets/user_avatar.dart';
import 'account_page_screen.dart';
import 'login_screen.dart';
import 'profile_edit_screen.dart';

class MyScreen extends StatefulWidget {
  const MyScreen({super.key, required this.repository});

  final ForumRepository repository;

  @override
  State<MyScreen> createState() => _MyScreenState();
}

class _MyScreenState extends State<MyScreen> {
  AccountOverview? _overview;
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
          _overview = null;
          _loading = false;
        });
        return;
      }

      final overview = await widget.repository.fetchAccountOverview();
      if (!mounted) return;
      setState(() {
        _session = session;
        _overview = overview;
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

  Future<void> _logout() async {
    await widget.repository.logout();
    if (!mounted) return;
    setState(() {
      _session = null;
      _overview = null;
    });
  }

  Future<void> _openProfileEdit() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ProfileEditScreen(repository: widget.repository),
      ),
    );
    if (!mounted || changed != true) return;
    await _load();
  }

  void _open(AccountShortcut shortcut) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AccountPageScreen(
          repository: widget.repository,
          title: shortcut.title,
          url: shortcut.url,
          referer: 'https://i.pcbeta.com/home.php?mod=spacecp',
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
            SliverAppBar(
              pinned: true,
              title: const Text('我的'),
            ),
            if (_loading)
              const LoadingSliver(message: '正在加载账号信息')
            else if (_session == null)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _LoginRequiredPanel(onLogin: _openLogin),
              )
            else if (_error != null)
              ErrorSliver(
                message: '账号信息加载失败\n$_error',
                onRetry: _load,
              )
            else if (_overview == null)
              const EmptySliver(message: '没有账号信息')
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    _ProfileHeader(
                      overview: _overview!,
                      onLogout: _logout,
                    ),
                    const SizedBox(height: 12),
                    _ShortcutPanel(
                      shortcuts: _overview!.shortcuts,
                      onOpen: _open,
                    ),
                    const SizedBox(height: 12),
                    _CreditPanel(fields: _overview!.credits),
                    const SizedBox(height: 12),
                    _ProfileDetailPanel(
                      fields: _overview!.profileFields,
                      onEdit: _openProfileEdit,
                    ),
                  ]),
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
    final colors = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: AppPalette.primarySoft,
                borderRadius: AppRadii.card,
                border: Border.all(color: AppPalette.border),
              ),
              child: Icon(
                Icons.person_outline,
                size: 34,
                color: colors.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              '登录远景论坛',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              '登录后查看积分、帖子、收藏和账号资料。',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppPalette.textMuted,
                  ),
            ),
            const SizedBox(height: 18),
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

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({
    required this.overview,
    required this.onLogout,
  });

  final AccountOverview overview;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SurfaceCard(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 10, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                UserAvatar(url: overview.avatarUrl, size: 60),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        overview.session.username,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w900,
                          color: AppPalette.text,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        overview.groupName ?? '远景论坛用户',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: AppPalette.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: '退出登录',
                  onPressed: onLogout,
                  icon: const Icon(Icons.logout),
                ),
              ],
            ),
            if (overview.groupProgress?.isNotEmpty == true) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppPalette.surfaceSoft,
                  borderRadius: AppRadii.chip,
                  border: Border.all(color: AppPalette.border),
                ),
                child: Text(
                  overview.groupProgress!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppPalette.textMuted,
                    height: 1.25,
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

class _ShortcutPanel extends StatelessWidget {
  const _ShortcutPanel({
    required this.shortcuts,
    required this.onOpen,
  });

  final List<AccountShortcut> shortcuts;
  final ValueChanged<AccountShortcut> onOpen;

  @override
  Widget build(BuildContext context) {
    final visibleShortcuts = shortcuts
        .where((shortcut) => !_isHiddenAccountShortcut(shortcut))
        .toList();

    return _PanelShell(
      title: '常用入口',
      icon: Icons.grid_view_outlined,
      child: visibleShortcuts.isEmpty
          ? const _EmptyPanelText('暂无快捷入口')
          : GridView.builder(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: visibleShortcuts.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 6,
                mainAxisSpacing: 6,
                childAspectRatio: 1.22,
              ),
              itemBuilder: (context, index) {
                final shortcut = visibleShortcuts[index];
                return _ShortcutTile(
                  shortcut: shortcut,
                  onTap: () => onOpen(shortcut),
                );
              },
            ),
    );
  }
}

class _ShortcutTile extends StatelessWidget {
  const _ShortcutTile({
    required this.shortcut,
    required this.onTap,
  });

  final AccountShortcut shortcut;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                color: AppPalette.primarySoft,
                borderRadius: AppRadii.card,
              ),
              child: Icon(
                _iconFor(shortcut.title),
                size: 21,
                color: colors.primary,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              shortcut.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _iconFor(String title) {
    if (title.contains('任务')) return Icons.task_alt;
    if (title.contains('帖子')) return Icons.article_outlined;
    if (title.contains('收藏')) return Icons.bookmarks_outlined;
    if (title.contains('私信') || title.contains('消息')) {
      return Icons.mail_outline;
    }
    if (title.contains('提醒') || title.contains('信息')) {
      return Icons.inbox_outlined;
    }
    if (title.contains('资料') || title.contains('设置')) {
      return Icons.manage_accounts_outlined;
    }
    return Icons.open_in_new;
  }
}

class _CreditPanel extends StatelessWidget {
  const _CreditPanel({required this.fields});

  final List<AccountField> fields;

  @override
  Widget build(BuildContext context) {
    final ordered = _orderedFields(
      fields,
      const ['积分', 'PB币', '威望', '贡献', '技术', '活跃'],
    );

    return _PanelShell(
      title: '积分概览',
      icon: Icons.stacked_bar_chart_outlined,
      child: ordered.isEmpty
          ? const _EmptyPanelText('暂无积分数据')
          : GridView.builder(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: ordered.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                childAspectRatio: 1.45,
              ),
              itemBuilder: (context, index) {
                final field = ordered[index];
                return _CreditCell(field: field);
              },
            ),
    );
  }
}

class _CreditCell extends StatelessWidget {
  const _CreditCell({required this.field});

  final AccountField field;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppPalette.surfaceSoft,
        borderRadius: AppRadii.card,
        border: Border.all(color: AppPalette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            field.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(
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
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w900,
              color: AppPalette.text,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileDetailPanel extends StatelessWidget {
  const _ProfileDetailPanel({
    required this.fields,
    required this.onEdit,
  });

  final List<AccountField> fields;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final useful = fields
        .where((field) => field.label.trim().isNotEmpty)
        .where((field) => field.value.trim().isNotEmpty)
        .toList();

    return _PanelShell(
      title: '资料明细',
      icon: Icons.badge_outlined,
      trailing: TextButton.icon(
        onPressed: onEdit,
        icon: const Icon(Icons.edit_outlined, size: 17),
        label: const Text('修改'),
      ),
      child: useful.isEmpty
          ? const _EmptyPanelText('暂无资料数据')
          : Column(
              children: [
                for (var index = 0; index < useful.length; index++) ...[
                  _DetailRow(field: useful[index]),
                  if (index != useful.length - 1)
                    const Divider(height: 1, indent: 88),
                ],
              ],
            ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.field});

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
            width: 76,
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
          const SizedBox(width: 12),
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

class _PanelShell extends StatelessWidget {
  const _PanelShell({
    required this.title,
    required this.icon,
    required this.child,
    this.trailing,
  });

  final String title;
  final IconData icon;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 19),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

class _EmptyPanelText extends StatelessWidget {
  const _EmptyPanelText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: AppPalette.textMuted,
          ),
    );
  }
}

List<AccountField> _orderedFields(
  List<AccountField> fields,
  List<String> preferredLabels,
) {
  final remaining = [...fields];
  final ordered = <AccountField>[];
  for (final label in preferredLabels) {
    final index = remaining.indexWhere((field) => field.label == label);
    if (index < 0) continue;
    ordered.add(remaining.removeAt(index));
  }
  ordered.addAll(remaining);
  return ordered;
}

bool _isHiddenAccountShortcut(AccountShortcut shortcut) {
  final title = shortcut.title.trim();
  return title.contains('消息') || title.contains('提醒') || title.contains('个人资料');
}
