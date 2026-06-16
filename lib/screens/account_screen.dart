import 'package:flutter/material.dart';

import '../models/account_overview.dart';
import '../services/forum_repository.dart';
import '../widgets/async_state.dart';
import 'account_page_screen.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key, required this.repository});

  final ForumRepository repository;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  AccountOverview? _overview;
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
      final overview = await widget.repository.fetchAccountOverview();
      if (!mounted) return;
      setState(() {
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
              title: const Text('个人中心'),
            ),
            if (_loading)
              const LoadingSliver(message: '正在加载账号信息')
            else if (_error != null)
              ErrorSliver(
                message: '账号信息加载失败\n$_error',
                onRetry: _load,
              )
            else if (_overview == null)
              const EmptySliver(message: '没有账号信息')
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    _AccountHeader(overview: _overview!),
                    const SizedBox(height: 12),
                    _FieldSection(
                      title: '积分',
                      icon: Icons.stacked_bar_chart_outlined,
                      fields: _overview!.credits,
                      emptyText: '暂无积分数据',
                    ),
                    const SizedBox(height: 12),
                    _FieldSection(
                      title: '资料',
                      icon: Icons.badge_outlined,
                      fields: _overview!.profileFields,
                      emptyText: '暂无资料数据',
                    ),
                    const SizedBox(height: 12),
                    _ShortcutSection(
                      shortcuts: _overview!.shortcuts,
                      onOpen: _open,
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

class _AccountHeader extends StatelessWidget {
  const _AccountHeader({required this.overview});

  final AccountOverview overview;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: colorScheme.primaryContainer,
              child: Icon(
                Icons.person_outline,
                color: colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    overview.session.username,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    overview.groupName ?? '远景论坛用户',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.black54,
                        ),
                  ),
                  if (overview.groupProgress != null &&
                      overview.groupProgress!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      overview.groupProgress!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Colors.black45,
                          ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FieldSection extends StatelessWidget {
  const _FieldSection({
    required this.title,
    required this.icon,
    required this.fields,
    required this.emptyText,
  });

  final String title;
  final IconData icon;
  final List<AccountField> fields;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 19),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (fields.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  emptyText,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.black45,
                      ),
                ),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final field in fields)
                    _InfoPill(label: field.label, value: field.value),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 96, maxWidth: 180),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF7FAFC),
        border: Border.all(color: const Color(0xFFE3E8F0)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Colors.black54,
                ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}

class _ShortcutSection extends StatelessWidget {
  const _ShortcutSection({
    required this.shortcuts,
    required this.onOpen,
  });

  final List<AccountShortcut> shortcuts;
  final ValueChanged<AccountShortcut> onOpen;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(
        children: [
          for (var index = 0; index < shortcuts.length; index++) ...[
            ListTile(
              leading: Icon(_iconFor(shortcuts[index].title)),
              title: Text(shortcuts[index].title),
              subtitle: Text(shortcuts[index].subtitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => onOpen(shortcuts[index]),
            ),
            if (index != shortcuts.length - 1) const Divider(height: 1),
          ],
        ],
      ),
    );
  }

  IconData _iconFor(String title) {
    return switch (title) {
      '任务' => Icons.task_alt,
      '我的帖子' => Icons.article_outlined,
      '收藏' => Icons.bookmarks_outlined,
      '私信' => Icons.mail_outline,
      '提醒' => Icons.notifications_none,
      _ => Icons.manage_accounts_outlined,
    };
  }
}
