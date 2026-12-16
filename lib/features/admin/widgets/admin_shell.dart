import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/role_shell.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/state/auth_controller.dart';
import '../../profile/pages/profile_pages.dart';

const adminNavTabs = [
  NavTab('Dasbor', Icons.analytics_outlined),
  NavTab('Produk', Icons.inventory_2_outlined),
  NavTab('Pesanan', Icons.local_shipping_outlined),
  NavTab('Promo', Icons.local_offer_outlined),
  NavTab('Pencairan', Icons.account_balance_wallet_outlined),
  NavTab('Pengguna', Icons.manage_accounts_outlined),
];

/// Kerangka responsif khusus Panel Admin: sidebar permanen di desktop/tablet (>= 840px)
/// dan bottom navigation khusus Admin di ponsel (< 840px).
class AdminShell extends ConsumerWidget {
  const AdminShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDemo = ref.watch(authControllerProvider.select((a) => a.isDemo));
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 840;
        if (wide) {
          return Scaffold(
            backgroundColor: AppColors.bgApp,
            body: Row(
              children: [
                Container(
                  width: 236,
                  decoration: const BoxDecoration(
                    color: AppColors.forest950,
                    border: Border(right: BorderSide(color: Color(0x1FFFFFFF))),
                  ),
                  child: SafeArea(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
                          child: Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: AppColors.orange500,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(Icons.admin_panel_settings_rounded, color: AppColors.brown900, size: 22),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Shareasa Admin', style: AppText.bodySm.w800.white),
                                    Text(
                                      isDemo ? 'Mode Demo' : 'Supabase Live',
                                      style: AppText.micro.copyWith(color: AppColors.orange500),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Divider(color: Color(0x1FFFFFFF), height: 1),
                        const SizedBox(height: 10),
                        Expanded(
                          child: ListView(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            children: [
                              for (var i = 0; i < adminNavTabs.length; i++) ...[
                                _SidebarItem(
                                  tab: adminNavTabs[i],
                                  selected: i == shell.currentIndex,
                                  onTap: () => shell.goBranch(i, initialLocation: i == shell.currentIndex),
                                ),
                                const SizedBox(height: 4),
                              ],
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: ShButton(
                            label: 'Keluar Admin',
                            icon: Icons.logout_rounded,
                            variant: ShButtonVariant.danger,
                            small: true,
                            block: true,
                            onPressed: () => confirmLogout(context, ref),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(child: shell),
              ],
            ),
          );
        }
        return Scaffold(
          backgroundColor: AppColors.bgApp,
          body: shell,
          bottomNavigationBar: ShBottomNav(
            tabs: adminNavTabs,
            currentIndex: shell.currentIndex,
            onTap: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
          ),
        );
      },
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({required this.tab, required this.selected, required this.onTap});
  final NavTab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? const Color(0x26FFFFFF) : Colors.transparent,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            children: [
              Icon(tab.icon, size: 20, color: selected ? AppColors.orange500 : const Color(0xB3FFFFFF)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  tab.label,
                  style: AppText.bodySm.copyWith(
                    color: selected ? AppColors.white : const Color(0xCCFFFFFF),
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
