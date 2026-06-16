import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../core/app_theme.dart';
import '../core/constants.dart';

class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    this.url,
    this.size = 40,
  });

  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final avatarUrl =
        url?.trim().isNotEmpty == true ? url!.trim() : PcbetaUrls.defaultAvatar;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppPalette.primarySoft,
        borderRadius: AppRadii.card,
        border: Border.all(color: AppPalette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: _AvatarImage(url: avatarUrl),
    );
  }
}

class _AvatarImage extends StatelessWidget {
  const _AvatarImage({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    if (url.toLowerCase().split('?').first.endsWith('.svg')) {
      return SvgPicture.network(
        url,
        fit: BoxFit.cover,
        placeholderBuilder: (_) => const _AvatarPlaceholder(),
      );
    }

    return CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.cover,
      placeholder: (_, __) => const _AvatarPlaceholder(),
      errorWidget: (_, __, ___) => const _AvatarPlaceholder(),
    );
  }
}

class _AvatarPlaceholder extends StatelessWidget {
  const _AvatarPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Icon(
      Icons.person_outline,
      color: Theme.of(context).colorScheme.onPrimaryContainer,
    );
  }
}
