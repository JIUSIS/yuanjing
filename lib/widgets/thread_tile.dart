import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/forum_thread.dart';
import 'surface_card.dart';

class ThreadTile extends StatelessWidget {
  const ThreadTile({
    super.key,
    required this.thread,
    required this.onTap,
  });

  final ForumThread thread;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final titleColor = _colorFromValue(thread.titleColorValue) ??
        (thread.isLocked ? AppPalette.textMuted : AppPalette.primaryStrong);
    final authorColor =
        _colorFromValue(thread.authorColorValue) ?? AppPalette.primaryStrong;
    final lastAuthorColor = _colorFromValue(thread.lastAuthorColorValue) ??
        AppPalette.primaryStrong;
    final badgeColor = thread.isSticky
        ? const Color(0xFFFFF3D6)
        : Theme.of(context).colorScheme.surfaceContainerHighest;

    return SurfaceCard(
      child: InkWell(
        borderRadius: AppRadii.card,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (thread.category != null || thread.isSticky) ...[
                    Container(
                      constraints: const BoxConstraints(maxWidth: 72),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: badgeColor,
                        borderRadius: AppRadii.chip,
                        border: Border.all(color: AppPalette.border),
                      ),
                      child: Text(
                        thread.isSticky ? '置顶' : thread.category!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Text(
                      thread.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            height: 1.35,
                            color: titleColor,
                            fontWeight: thread.isSticky
                                ? FontWeight.w900
                                : FontWeight.w800,
                          ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _Meta(
                    icon: Icons.person_outline,
                    text: thread.author ?? '未知',
                    color: authorColor,
                  ),
                  if (thread.createdAt != null)
                    _Meta(icon: Icons.schedule, text: thread.createdAt!),
                  if (thread.replies != null)
                    _Meta(
                      icon: Icons.mode_comment_outlined,
                      text: '${thread.replies}',
                    ),
                  if (thread.views != null)
                    _Meta(
                      icon: Icons.visibility_outlined,
                      text: '${thread.views}',
                    ),
                ],
              ),
              if (thread.lastReplyAt != null || thread.lastAuthor != null) ...[
                const SizedBox(height: 6),
                Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(text: '最后回复 '),
                      if (thread.lastAuthor?.isNotEmpty == true)
                        TextSpan(
                          text: thread.lastAuthor,
                          style: TextStyle(color: lastAuthorColor),
                        ),
                      if (thread.lastReplyAt?.isNotEmpty == true)
                        TextSpan(text: ' ${thread.lastReplyAt}'),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppPalette.textMuted,
                      ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text, this.color});

  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: AppPalette.textMuted),
        const SizedBox(width: 3),
        Text(
          text,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: color ?? AppPalette.textMuted,
              ),
        ),
      ],
    );
  }
}

Color? _colorFromValue(int? value) {
  return value == null ? null : Color(value);
}
