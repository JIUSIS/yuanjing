import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../core/app_theme.dart';
import '../models/forum_board.dart';

class BoardCard extends StatelessWidget {
  const BoardCard({
    super.key,
    required this.board,
    required this.onTap,
  });

  final ForumBoard board;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final nameColor =
        _colorFromValue(board.nameColorValue) ?? colorScheme.primary;
    final moderatorColor =
        _colorFromValue(board.moderatorsColorValue) ?? AppPalette.textMuted;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _BoardIcon(url: board.iconUrl),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          board.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: nameColor,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if ((board.todayCount ?? 0) > 0) ...[
                        const SizedBox(width: 8),
                        _TodayBadge(count: board.todayCount!),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  _SubtitleText(
                    board: board,
                    fallbackColor: moderatorColor,
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 10,
                    runSpacing: 4,
                    children: [
                      _MetaText(
                        icon: Icons.article_outlined,
                        text: '主题 ${_formatCount(board.threadCount)}',
                      ),
                      _MetaText(
                        icon: Icons.chat_bubble_outline,
                        text: '帖数 ${_formatCount(board.postCount)}',
                      ),
                      if (board.lastPostAt?.isNotEmpty == true ||
                          board.lastPostTitle?.isNotEmpty == true)
                        _MetaText(
                          icon: Icons.update,
                          textSpan: _lastPostTextSpan(context),
                          maxWidth: MediaQuery.sizeOf(context).width - 126,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right, color: Colors.black26, size: 20),
          ],
        ),
      ),
    );
  }

  TextSpan _lastPostTextSpan(BuildContext context) {
    final title = board.lastPostTitle;
    final at = board.lastPostAt;
    final author = board.lastPostAuthor;
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(
          color: AppPalette.textMuted,
          fontWeight: FontWeight.w600,
        );
    final spans = <TextSpan>[];
    void addSeparator() {
      if (spans.isNotEmpty) spans.add(TextSpan(text: ' · ', style: style));
    }

    if (title != null && title.isNotEmpty) {
      spans.add(
        TextSpan(
          text: title,
          style: style?.copyWith(
            color: _colorFromValue(board.lastPostTitleColorValue) ??
                AppPalette.textMuted,
          ),
        ),
      );
    }
    if (at != null && at.isNotEmpty) {
      addSeparator();
      spans.add(TextSpan(text: at, style: style));
    }
    if (author != null && author.isNotEmpty) {
      addSeparator();
      spans.add(
        TextSpan(
          text: author,
          style: style?.copyWith(
            color: _colorFromValue(board.lastPostAuthorColorValue) ??
                AppPalette.textMuted,
          ),
        ),
      );
    }
    return spans.isEmpty
        ? TextSpan(text: '最后发表', style: style)
        : TextSpan(children: spans);
  }
}

class _SubtitleText extends StatelessWidget {
  const _SubtitleText({
    required this.board,
    required this.fallbackColor,
  });

  final ForumBoard board;
  final Color fallbackColor;

  @override
  Widget build(BuildContext context) {
    final description = board.description;
    final moderators = board.moderators;
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(
          color: AppPalette.textMuted,
          height: 1.25,
        );

    if (description != null && description.isNotEmpty) {
      return Text(
        description,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
    }

    if (moderators != null && moderators.isNotEmpty) {
      return Text.rich(
        TextSpan(
          children: [
            TextSpan(text: '版主：', style: style),
            TextSpan(
              text: moderators,
              style: style?.copyWith(color: fallbackColor),
            ),
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }

    return Text(
      '打开板块查看最新主题',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
  }
}

class _BoardIcon extends StatelessWidget {
  const _BoardIcon({required this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isSvg = url != null && url!.toLowerCase().endsWith('.svg');

    return Container(
      width: 40,
      height: 40,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer,
        borderRadius: AppRadii.card,
        border: Border.all(color: AppPalette.border),
      ),
      child: url == null
          ? _FallbackIcon(colorScheme)
          : isSvg
              ? SvgPicture.network(
                  url!,
                  fit: BoxFit.cover,
                  placeholderBuilder: (_) => _FallbackIcon(colorScheme),
                )
              : CachedNetworkImage(
                  imageUrl: url!,
                  fit: BoxFit.cover,
                  errorWidget: (_, __, ___) => _FallbackIcon(colorScheme),
                ),
    );
  }
}

class _FallbackIcon extends StatelessWidget {
  const _FallbackIcon(this.colorScheme);

  final ColorScheme colorScheme;

  @override
  Widget build(BuildContext context) {
    return Icon(
      Icons.forum_outlined,
      size: 21,
      color: colorScheme.onPrimaryContainer,
    );
  }
}

class _TodayBadge extends StatelessWidget {
  const _TodayBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFFFFEEF0),
        borderRadius: AppRadii.chip,
        border: Border.all(color: const Color(0xFFFFCCD3)),
      ),
      child: Text(
        '今日 $count',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: const Color(0xFFBF2737),
              fontWeight: FontWeight.w800,
              height: 1,
            ),
      ),
    );
  }
}

class _MetaText extends StatelessWidget {
  const _MetaText({
    required this.icon,
    this.text,
    this.textSpan,
    this.maxWidth,
  });

  final IconData icon;
  final String? text;
  final InlineSpan? textSpan;
  final double? maxWidth;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth ?? 120),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppPalette.textMuted),
          const SizedBox(width: 3),
          Flexible(
            child: textSpan == null
                ? Text(
                    text ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppPalette.textMuted,
                          fontWeight: FontWeight.w600,
                        ),
                  )
                : Text.rich(
                    textSpan!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
          ),
        ],
      ),
    );
  }
}

String _formatCount(int? value) {
  if (value == null) return '-';
  if (value >= 10000) {
    final compact = value / 10000;
    final text = compact >= 10
        ? compact.toStringAsFixed(0)
        : compact.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
    return '$text万';
  }
  return value.toString();
}

Color? _colorFromValue(int? value) {
  return value == null ? null : Color(value);
}
