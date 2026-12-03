import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_theme.dart';
import 'buttons.dart';

/// `.app-topbar` — tinggi 56px, terang (putih) atau gelap (forest-900).
class ShTopBar extends StatelessWidget implements PreferredSizeWidget {
  const ShTopBar({
    super.key,
    required this.title,
    this.back = true,
    this.dark = false,
    this.actions = const [],
    this.onBack,
  });

  final String title;
  final bool back;
  final bool dark;
  final List<Widget> actions;
  final VoidCallback? onBack;

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    final fg = dark ? AppColors.white : AppColors.textPrimary;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Material(
        color: dark ? AppColors.forest900 : AppColors.white,
        child: SafeArea(
          bottom: false,
          child: Container(
            height: 56,
            padding: EdgeInsets.only(left: back ? 8 : 16, right: 12),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: dark ? const Color(0x14FFFFFF) : AppColors.border),
              ),
            ),
            child: Row(
              children: [
                if (back) ...[
                  ShIconButton(
                    icon: Icons.arrow_back_rounded,
                    color: fg,
                    tooltip: 'Kembali',
                    onTap: onBack ?? () => goBack(context),
                  ),
                  const SizedBox(width: 4),
                ],
                Expanded(
                  child: Text(
                    title,
                    style: AppText.section.copyWith(color: fg),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
                for (final a in actions) ...[const SizedBox(width: 8), a],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Kembali ke layar sebelumnya; bila tidak ada riwayat → ke beranda peran.
void goBack(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go('/home');
  }
}
