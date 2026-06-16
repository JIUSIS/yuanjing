import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_theme.dart';
import '../models/forum_post.dart';
import 'user_avatar.dart';

class PostCard extends StatelessWidget {
  const PostCard({
    super.key,
    required this.post,
    this.onOpenUrl,
  });

  final ForumPost post;
  final Future<bool> Function(String url)? onOpenUrl;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                UserAvatar(url: post.avatarUrl),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              post.author,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: _colorFromValue(post.authorColorValue) ??
                                    AppPalette.text,
                              ),
                            ),
                          ),
                          if (post.postUrl?.isNotEmpty == true)
                            IconButton(
                              tooltip: '楼层链接',
                              visualDensity: VisualDensity.compact,
                              iconSize: 18,
                              onPressed: () => _handleUrl(post.postUrl!),
                              icon: const Icon(Icons.link),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Wrap(
                        spacing: 8,
                        runSpacing: 3,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _Meta(icon: Icons.layers_outlined, text: post.floor),
                          if (post.postedAt.isNotEmpty)
                            _Meta(icon: Icons.schedule, text: post.postedAt),
                          if (post.authorProfileUrl?.isNotEmpty == true)
                            _MetaAction(
                              icon: Icons.person_search_outlined,
                              text: '作者主页',
                              onTap: () => _handleUrl(post.authorProfileUrl!),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            HtmlWidget(
              post.html,
              customStylesBuilder: _postCustomStyles,
              onTapImage: (image) => _openImagePreview(context, image),
              textStyle: theme.textTheme.bodyMedium?.copyWith(
                color: AppPalette.text,
                height: 1.58,
              ),
              onTapUrl: (url) async => _handleUrl(url),
            ),
            if (post.attachments.isNotEmpty) ...[
              const SizedBox(height: 12),
              _AttachmentList(attachments: post.attachments),
            ],
          ],
        ),
      ),
    );
  }

  Future<bool> _handleUrl(String url) {
    return onOpenUrl?.call(url) ?? _openUrl(url);
  }
}

class _AttachmentList extends StatelessWidget {
  const _AttachmentList({required this.attachments});

  final List<PostAttachment> attachments;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppPalette.surfaceSoft,
        borderRadius: AppRadii.card,
        border: Border.all(color: AppPalette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 9, 10, 4),
            child: Row(
              children: [
                const Icon(
                  Icons.download_for_offline_outlined,
                  size: 17,
                  color: AppPalette.primaryStrong,
                ),
                const SizedBox(width: 6),
                Text(
                  '附件',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppPalette.primaryStrong,
                  ),
                ),
              ],
            ),
          ),
          for (var index = 0; index < attachments.length; index++) ...[
            if (index > 0) const Divider(height: 1, indent: 10, endIndent: 10),
            InkWell(
              onTap: () => _openUrl(attachments[index].url),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.attach_file,
                      size: 18,
                      color: Color(0xFF69758A),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            attachments[index].title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF1F2A44),
                            ),
                          ),
                          if (attachments[index].meta?.isNotEmpty == true) ...[
                            const SizedBox(height: 2),
                            Text(
                              attachments[index].meta!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: AppPalette.textMuted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.open_in_new,
                      size: 16,
                      color: Color(0xFF69758A),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text});

  final IconData icon;
  final String text;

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
                color: AppPalette.textMuted,
              ),
        ),
      ],
    );
  }
}

class _MetaAction extends StatelessWidget {
  const _MetaAction({
    required this.icon,
    required this.text,
    required this.onTap,
  });

  final IconData icon;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadii.chip,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
        child: _Meta(icon: icon, text: text),
      ),
    );
  }
}

StylesMap? _postCustomStyles(element) {
  if (_isQuoteElement(element)) {
    return const {
      'background-color': '#F4F7FA',
      'border-left': '4px solid #1F7FC4',
      'border-radius': '6px',
      'color': '#172033',
      'display': 'block',
      'margin': '8px 0',
      'padding': '10px 12px',
    };
  }

  if (element.localName == 'pre' || element.localName == 'code') {
    return const {
      'background-color': '#F8FBFF',
      'border-radius': '6px',
      'color': '#172033',
      'padding': '8px',
    };
  }

  if (element.localName == 'a') {
    return const {
      'color': '#155F98',
      'text-decoration': 'none',
    };
  }

  if (_shouldNormalizeTextColor(element.localName)) {
    return const {'color': '#172033'};
  }

  return null;
}

bool _shouldNormalizeTextColor(String? tagName) {
  return tagName == 'font' ||
      tagName == 'span' ||
      tagName == 'p' ||
      tagName == 'div' ||
      tagName == 'td' ||
      tagName == 'li' ||
      tagName == 'strong' ||
      tagName == 'em';
}

bool _isQuoteElement(element) {
  return element.localName == 'blockquote' ||
      element.classes.contains('quote') ||
      element.classes.contains('blockquote') ||
      element.classes.contains('locked');
}

void _openImagePreview(BuildContext context, ImageMetadata image) {
  final url = _previewImageUrl(image);
  if (url == null) return;

  Navigator.of(context, rootNavigator: true).push<void>(
    PageRouteBuilder(
      opaque: true,
      barrierColor: Colors.black,
      pageBuilder: (_, __, ___) => _ImagePreviewScreen(
        url: url,
        title: image.title ?? image.alt,
      ),
      transitionsBuilder: (_, animation, __, child) {
        return FadeTransition(opacity: animation, child: child);
      },
    ),
  );
}

String? _previewImageUrl(ImageMetadata image) {
  for (final source in image.sources) {
    if (source.url.trim().isNotEmpty) return source.url;
  }
  return null;
}

class _ImagePreviewScreen extends StatelessWidget {
  const _ImagePreviewScreen({required this.url, this.title});

  final String url;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final label = title?.trim();

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return InteractiveViewer(
                  minScale: 1,
                  maxScale: 6,
                  boundaryMargin: const EdgeInsets.all(120),
                  child: SizedBox(
                    width: constraints.maxWidth,
                    height: constraints.maxHeight,
                    child: CachedNetworkImage(
                      imageUrl: url,
                      fit: BoxFit.contain,
                      placeholder: (_, __) => const Center(
                        child: SizedBox(
                          width: 32,
                          height: 32,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white70,
                          ),
                        ),
                      ),
                      errorWidget: (_, __, ___) => const Center(
                        child: Icon(
                          Icons.broken_image_outlined,
                          color: Colors.white70,
                          size: 42,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
              child: Row(
                children: [
                  IconButton.filledTonal(
                    tooltip: '关闭',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                  if (label?.isNotEmpty == true) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        label!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ] else
                    const Spacer(),
                  IconButton.filledTonal(
                    tooltip: '浏览器打开',
                    onPressed: () => _openUrl(url),
                    icon: const Icon(Icons.open_in_new),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Future<bool> _openUrl(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null) return false;
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}

Color? _colorFromValue(int? value) {
  return value == null ? null : Color(value);
}
