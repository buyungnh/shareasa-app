import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

enum ShButtonVariant { primary, accent, sage, secondary, outline, ghost, danger, glass }

/// `.btn` — tombol pill dengan varian dari `components.css`.
class ShButton extends StatelessWidget {
  const ShButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = ShButtonVariant.primary,
    this.small = false,
    this.block = false,
    this.icon,
    this.trailingIcon,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final ShButtonVariant variant;
  final bool small;
  final bool block;
  final IconData? icon;
  final IconData? trailingIcon;
  final bool loading;

  (Color bg, Color fg, BorderSide? border, List<BoxShadow>? shadow) get _style => switch (variant) {
        ShButtonVariant.primary => (
            AppColors.forest700,
            AppColors.white,
            null,
            const [BoxShadow(color: Color(0x38245B45), blurRadius: 12, offset: Offset(0, 4))],
          ),
        ShButtonVariant.accent => (
            AppColors.orange500,
            AppColors.brown900,
            null,
            const [BoxShadow(color: Color(0x52E9A85B), blurRadius: 12, offset: Offset(0, 4))],
          ),
        ShButtonVariant.sage => (AppColors.sage500, AppColors.white, null, null),
        ShButtonVariant.secondary => (AppColors.sage100, AppColors.forest700, null, null),
        ShButtonVariant.outline => (
            AppColors.white,
            AppColors.forest700,
            const BorderSide(color: AppColors.forest700, width: 1.5),
            null,
          ),
        ShButtonVariant.ghost => (Colors.transparent, AppColors.textSecondary, null, null),
        ShButtonVariant.danger => (
            AppColors.errorBg,
            AppColors.error,
            const BorderSide(color: Color(0x33C94040)),
            null,
          ),
        ShButtonVariant.glass => (const Color(0x29FFFFFF), AppColors.white, null, null),
      };

  @override
  Widget build(BuildContext context) {
    final (bg, fg, border, shadow) = _style;
    final disabled = onPressed == null || loading;
    final textStyle = (small ? AppText.caption : AppText.body).copyWith(
      color: fg,
      fontWeight: FontWeight.w700,
      height: 1.2,
    );
    final iconSize = small ? 16.0 : 18.0;

    Widget content = Row(
      mainAxisSize: block ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading)
          SizedBox(
            width: iconSize,
            height: iconSize,
            child: CircularProgressIndicator(strokeWidth: 2.2, color: fg),
          )
        else if (icon != null)
          Icon(icon, size: iconSize, color: fg),
        if (loading || icon != null) const SizedBox(width: 8),
        Flexible(
          child: Text(label, style: textStyle, overflow: TextOverflow.ellipsis, maxLines: 1),
        ),
        if (trailingIcon != null) ...[
          const SizedBox(width: 8),
          Icon(trailingIcon, size: iconSize, color: fg),
        ],
      ],
    );

    return Opacity(
      opacity: disabled && !loading ? 0.5 : 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          boxShadow: disabled ? null : shadow,
        ),
        child: Material(
          color: bg,
          shape: StadiumBorder(side: border ?? BorderSide.none),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: disabled ? null : onPressed,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: small ? 36 : 46,
                minWidth: block ? double.infinity : 0,
              ),
              child: Padding(
                padding: small
                    ? const EdgeInsets.symmetric(horizontal: 14, vertical: 6)
                    : const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                child: Center(widthFactor: block ? null : 1, heightFactor: 1, child: content),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum ShIconButtonStyle { plain, glass, soft }

/// `.icon-btn` — tombol ikon bulat 38px, opsional titik notifikasi oranye.
class ShIconButton extends StatelessWidget {
  const ShIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.style = ShIconButtonStyle.plain,
    this.showDot = false,
    this.color,
    this.tooltip,
    this.size = 38,
    this.iconSize = 20,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final ShIconButtonStyle style;
  final bool showDot;
  final Color? color;
  final String? tooltip;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (style) {
      ShIconButtonStyle.plain => (Colors.transparent, color ?? AppColors.textPrimary),
      ShIconButtonStyle.glass => (const Color(0x24FFFFFF), AppColors.white),
      ShIconButtonStyle.soft => (AppColors.sage100, AppColors.forest700),
    };
    final button = Material(
      color: bg,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(icon, size: iconSize, color: fg),
              if (showDot)
                Positioned(
                  top: 7,
                  right: 8,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: AppColors.orange500,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: style == ShIconButtonStyle.glass ? AppColors.forest900 : AppColors.white,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}

/// Tautan teks tebal (mis. "Lupa kata sandi?", "Daftar Sekarang").
class ShTextLink extends StatelessWidget {
  const ShTextLink(this.label, {super.key, required this.onTap, this.color, this.underline = false, this.style});

  final String label;
  final VoidCallback onTap;
  final Color? color;
  final bool underline;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
        child: Text(
          label,
          style: (style ?? AppText.bodySm).copyWith(
            color: color ?? AppColors.forest700,
            fontWeight: FontWeight.w700,
            decoration: underline ? TextDecoration.underline : null,
            decorationColor: color ?? AppColors.forest700,
          ),
        ),
      ),
    );
  }
}
