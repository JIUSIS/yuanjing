import 'package:flutter/material.dart';

import '../core/app_theme.dart';

class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding,
    this.color = AppPalette.surface,
    this.borderColor = AppPalette.border,
    this.clipBehavior = Clip.antiAlias,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;
  final Color color;
  final Color borderColor;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    final content =
        padding == null ? child : Padding(padding: padding!, child: child);

    return Material(
      color: color,
      clipBehavior: clipBehavior,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.card,
        side: BorderSide(color: borderColor),
      ),
      child: onTap == null
          ? content
          : InkWell(
              borderRadius: AppRadii.card,
              onTap: onTap,
              child: content,
            ),
    );
  }
}
