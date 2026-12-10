import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/app_theme.dart';
import 'buttons.dart';

/// `.card` — putih, border 1px #EAE5DC, radius 18, bayangan xs.
class ShCard extends StatelessWidget {
  const ShCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.soft = false,
    this.onTap,
    this.color,
    this.borderColor,
    this.radius = AppRadius.lg,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool soft;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: borderColor ?? AppColors.border),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: AppShadows.xs,
      ),
      child: Material(
        color: color ?? (soft ? AppColors.cream50 : AppColors.white),
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: onTap == null
            ? Padding(padding: padding, child: child)
            : InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
    );
  }
}

/// `.hero-forest` — header gradien hijau tua dengan sudut bawah membulat 26px.
class HeroForest extends StatelessWidget {
  const HeroForest({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(16, 8, 16, 24),
    this.rounded = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool rounded;

  @override
  Widget build(BuildContext context) {
    final radius = rounded
        ? const BorderRadius.only(
            bottomLeft: Radius.circular(26),
            bottomRight: Radius.circular(26),
          )
        : BorderRadius.zero;
    return ClipRRect(
      borderRadius: radius,
      child: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppColors.heroGradient),
        child: Stack(
          children: [
            Positioned(
              right: -36,
              top: -28,
              child: Container(
                width: 150,
                height: 150,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [Color(0x4278A889), Color(0x0078A889)],
                    stops: [0, 0.7],
                  ),
                ),
              ),
            ),
            Padding(
              padding: padding,
              child: DefaultTextStyle.merge(
                style: const TextStyle(color: AppColors.white),
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Footer tombol yang menempel di bawah layar form (`.sticky-footer`).
class StickyFooter extends StatelessWidget {
  const StickyFooter({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 12), child: child),
      ),
    );
  }
}

/// `.progress` — bar 6px dengan isian gradien forest → sage.
class ShProgressBar extends StatelessWidget {
  const ShProgressBar({super.key, required this.value, this.height = 6, this.onDark = false});

  final double value;
  final double height;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: Container(
        height: height,
        color: onDark ? const Color(0x33FFFFFF) : AppColors.sage100,
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: value.clamp(0, 1).toDouble(),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: onDark ? null : AppColors.progressGradient,
              color: onDark ? AppColors.orange500 : null,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
            child: SizedBox(height: height),
          ),
        ),
      ),
    );
  }
}

enum BadgeTone { success, warning, error, info, neutral, forest, white, orange }

/// `.badge` — pill 11px/700 dengan warna semantik.
class StatusBadge extends StatelessWidget {
  const StatusBadge(this.label, {super.key, this.tone = BadgeTone.forest, this.icon});

  final String label;
  final BadgeTone tone;
  final IconData? icon;

  static (Color, Color) colorsOf(BadgeTone tone) => switch (tone) {
        BadgeTone.success => (AppColors.successBg, AppColors.success),
        BadgeTone.warning => (AppColors.warningBg, AppColors.warning),
        BadgeTone.error => (AppColors.errorBg, AppColors.error),
        BadgeTone.info => (AppColors.infoBg, AppColors.info),
        BadgeTone.neutral => (AppColors.brown100, AppColors.brown700),
        BadgeTone.forest => (AppColors.sage100, AppColors.forest700),
        BadgeTone.white => (AppColors.white, AppColors.forest700),
        BadgeTone.orange => (AppColors.orange100, AppColors.orange600),
      };

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = colorsOf(tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 12, color: fg), const SizedBox(width: 4)],
          Flexible(
            child: Text(
              label,
              style: AppText.micro.copyWith(color: fg, fontWeight: FontWeight.w700),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// `.kv-row` — baris label/nilai dengan garis putus-putus.
class KvRow extends StatelessWidget {
  const KvRow({
    super.key,
    required this.label,
    this.value,
    this.valueWidget,
    this.valueStyle,
    this.last = false,
  });

  final String label;
  final String? value;
  final Widget? valueWidget;
  final TextStyle? valueStyle;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: last ? null : const Border(bottom: BorderSide(color: AppColors.border, style: BorderStyle.solid)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Label panjang turun baris, bukan meluber ke kanan.
          Flexible(child: Text(label, style: AppText.bodySm.muted)),
          const SizedBox(width: 12),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: valueWidget ??
                  Text(
                    value ?? '-',
                    textAlign: TextAlign.right,
                    style: valueStyle ?? AppText.bodySm.w700.num,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

/// `.section-header` — judul seksi + tautan pill "Lihat Semua".
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.linkLabel, this.onLink, this.trailing});

  final String title;
  final String? linkLabel;
  final VoidCallback? onLink;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(child: Text(title, style: AppText.section)),
          ?trailing,
          if (linkLabel != null)
            Material(
              color: AppColors.sage100,
              shape: const StadiumBorder(),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: onLink,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                  child: Text(linkLabel!, style: AppText.label.forest),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

enum StateVariant { normal, error, success }

/// `.state-box` — tampilan kosong / galat / sukses dengan CTA opsional.
class StateBox extends StatelessWidget {
  const StateBox({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.variant = StateVariant.normal,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final StateVariant variant;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (variant) {
      StateVariant.normal => (AppColors.sage100, AppColors.forest700),
      StateVariant.error => (AppColors.errorBg, AppColors.error),
      StateVariant.success => (AppColors.successBg, AppColors.success),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(22)),
            child: Icon(icon, size: 32, color: fg),
          ),
          const SizedBox(height: 12),
          Text(title, style: AppText.section, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          Text(message, style: AppText.bodySm.secondary, textAlign: TextAlign.center),
          if (actionLabel != null) ...[
            const SizedBox(height: 20),
            ShButton(label: actionLabel!, onPressed: onAction, small: true),
          ],
        ],
      ),
    );
  }
}

/// Kotak ikon 36px (`.menu-row__icon`) — dipakai di baris menu & list.
class IconBox extends StatelessWidget {
  const IconBox({
    super.key,
    required this.icon,
    this.bg = AppColors.sage100,
    this.fg = AppColors.forest700,
    this.size = 36,
    this.iconSize = 20,
    this.radius = 10,
  });

  final IconData icon;
  final Color bg;
  final Color fg;
  final double size;
  final double iconSize;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(radius)),
      child: Icon(icon, size: iconSize, color: fg),
    );
  }
}

/// `.menu-list` + `.menu-row`.
class MenuList extends StatelessWidget {
  const MenuList({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i < children.length - 1) const Divider(height: 1),
          ],
        ],
      ),
    );
  }
}

class MenuRow extends StatelessWidget {
  const MenuRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.trailing,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              IconBox(
                icon: icon,
                bg: danger ? AppColors.errorBg : AppColors.sage100,
                fg: danger ? AppColors.error : AppColors.forest700,
                iconSize: 19,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppText.bodySm.w700.copyWith(color: danger ? AppColors.error : null),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(subtitle!, style: AppText.caption, maxLines: 2, overflow: TextOverflow.ellipsis),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              trailing ??
                  Icon(Icons.chevron_right_rounded, size: 20, color: danger ? AppColors.error : AppColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

/// `.quick-tile` — tile aksi cepat pastel 3 kolom.
class QuickTile extends StatelessWidget {
  const QuickTile({
    super.key,
    required this.icon,
    required this.label,
    required this.bg,
    required this.onTap,
    this.iconColor = AppColors.forest700,
  });

  final IconData icon;
  final String label;
  final Color bg;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: const BorderSide(color: Color(0x0F493A30)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: Column(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xD9FFFFFF),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: AppShadows.xs,
                ),
                child: Icon(icon, size: 22, color: iconColor),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                style: AppText.label.copyWith(height: 1.25),
                maxLines: 2,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// `.kpi-card`.
class KpiCard extends StatelessWidget {
  const KpiCard({super.key, required this.label, required this.value, this.icon, this.hint, this.valueColor});

  final String label;
  final String value;
  final IconData? icon;
  final String? hint;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[Icon(icon, size: 15, color: AppColors.sage500), const SizedBox(width: 6)],
              Expanded(child: Text(label, style: AppText.caption, maxLines: 1, overflow: TextOverflow.ellipsis)),
            ],
          ),
          const SizedBox(height: 4),
          Text(value, style: AppText.title.w800.num.copyWith(color: valueColor ?? AppColors.forest700)),
          if (hint != null) Text(hint!, style: AppText.micro.muted),
        ],
      ),
    );
  }
}

/// Avatar inisial (mis. "NK").
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar({
    super.key,
    required this.initials,
    this.size = 56,
    this.bg = AppColors.orange500,
    this.fg = AppColors.brown900,
  });

  final String initials;
  final double size;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle, border: Border.all(color: const Color(0x55FFFFFF), width: 2)),
      child: Text(initials, style: AppText.section.w800.copyWith(color: fg, fontSize: size * 0.34)),
    );
  }
}

/// Logo resmi Shareasa di kotak putih membulat.
class AppLogoBox extends StatelessWidget {
  const AppLogoBox({super.key, this.size = 82, this.radius = 22, this.padding = 6, this.shadow = true});

  final double size;
  final double radius;
  final double padding;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(radius),
        border: shadow ? null : Border.all(color: AppColors.border),
        boxShadow: shadow
            ? const [BoxShadow(color: Color(0x38000000), blurRadius: 26, offset: Offset(0, 10))]
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset('assets/logos/logo_shareasa_official.jpg', fit: BoxFit.contain),
    );
  }
}

/// Gambar makanan: aset SVG, aset raster, atau URL (Supabase Storage).
class FoodImage extends StatelessWidget {
  const FoodImage(
    this.source, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.radius = 0,
    this.background = AppColors.sage100,
  });

  final String source;
  final double? width;
  final double? height;
  final BoxFit fit;
  final double radius;
  final Color background;

  @override
  Widget build(BuildContext context) {
    Widget img;
    final fallback = Container(
      color: background,
      alignment: Alignment.center,
      child: const Icon(Icons.restaurant_rounded, color: AppColors.sage400),
    );
    if (source.isEmpty) {
      img = fallback;
    } else if (source.startsWith('http')) {
      img = CachedNetworkImage(
        imageUrl: source,
        fit: fit,
        width: width,
        height: height,
        placeholder: (_, _) => Container(color: background),
        errorWidget: (_, _, _) => fallback,
      );
    } else if (source.startsWith('blob:') || source.startsWith('data:')) {
      // Foto dari image_picker di web (Chrome) berupa URL blob.
      img = Image.network(source, fit: fit, width: width, height: height, errorBuilder: (_, _, _) => fallback);
    } else if (!source.startsWith('assets/')) {
      // Foto dari galeri/kamera perangkat (image_picker).
      img = Image.file(File(source), fit: fit, width: width, height: height, errorBuilder: (_, _, _) => fallback);
    } else if (source.endsWith('.svg')) {
      img = SvgPicture.asset(source, fit: fit, width: width, height: height);
    } else {
      img = Image.asset(source, fit: fit, width: width, height: height, errorBuilder: (_, _, _) => fallback);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Container(width: width, height: height, color: background, child: img),
    );
  }
}
