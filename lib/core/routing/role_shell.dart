import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/models/models.dart';
import '../../shared/state/app_store.dart';
import '../theme/app_theme.dart';

class NavTab {
  const NavTab(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// Tab bottom nav per peran — `ROLE_TABS` di `js/navigation.js`.
const roleTabs = {
  AppRole.donor: [
    NavTab('Beranda', Icons.home_rounded),
    NavTab('Donasi', Icons.card_giftcard_rounded),
    NavTab('Fidyah', Icons.calculate_outlined),
    NavTab('Riwayat', Icons.schedule_rounded),
    NavTab('Profil', Icons.person_outline_rounded),
  ],
  AppRole.umkm: [
    NavTab('Beranda', Icons.home_rounded),
    NavTab('Produk', Icons.inventory_2_outlined),
    NavTab('Permintaan', Icons.inbox_outlined),
    NavTab('Distribusi', Icons.local_shipping_outlined),
    NavTab('Toko', Icons.storefront_outlined),
  ],
  AppRole.beneficiary: [
    NavTab('Beranda', Icons.home_rounded),
    NavTab('Makanan', Icons.restaurant_rounded),
    NavTab('Permintaan', Icons.list_alt_rounded),
    NavTab('Profil', Icons.person_outline_rounded),
  ],
};

/// Kerangka layar tab utama + bottom nav (`.bottom-nav`).
class RoleShell extends ConsumerWidget {
  const RoleShell({super.key, required this.role, required this.shell});

  final AppRole role;
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tabs = roleTabs[role]!;
    final pending = role == AppRole.umkm
        ? ref.watch(appStoreProvider.select((s) => s.pendingRequestsFor(s.myUmkmId)))
        : 0;
    final pendingAcc = role == AppRole.umkm
        ? ref.watch(appStoreProvider.select((s) => s.pendingPaymentAccFor(s.myUmkmId).length))
        : 0;
    return Scaffold(
      body: shell,
      bottomNavigationBar: ShBottomNav(
        tabs: tabs,
        currentIndex: shell.currentIndex,
        badges: {
          if (role == AppRole.umkm && pending > 0) 2: pending,
          if (role == AppRole.umkm && pendingAcc > 0) 3: pendingAcc,
        },
        onTap: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
      ),
    );
  }
}

class ShBottomNav extends StatelessWidget {
  const ShBottomNav({
    super.key,
    required this.tabs,
    required this.currentIndex,
    required this.onTap,
    this.badges = const {},
  });

  final List<NavTab> tabs;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final Map<int, int> badges;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
        boxShadow: AppShadows.nav,
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 10),
            child: Row(
              children: [
                for (var i = 0; i < tabs.length; i++)
                  Expanded(
                    child: _NavItem(
                      tab: tabs[i],
                      active: i == currentIndex,
                      badge: badges[i] ?? 0,
                      onTap: () => onTap(i),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.tab, required this.active, required this.badge, required this.onTap});

  final NavTab tab;
  final bool active;
  final int badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.forest700 : AppColors.textMuted;
    return Semantics(
      selected: active,
      button: true,
      label: tab.label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 44,
                  height: 28,
                  decoration: BoxDecoration(
                    color: active ? AppColors.sage100 : Colors.transparent,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Icon(tab.icon, size: 21, color: color),
                ),
                const SizedBox(height: 3),
                Text(
                  tab.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.micro.copyWith(
                    color: color,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ],
            ),
            if (badge > 0)
              Positioned(
                top: 0,
                right: 0,
                left: 30,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 16),
                    height: 16,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.orange500,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      '$badge',
                      style: AppText.micro.copyWith(fontSize: 10, fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
