import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/state/app_store.dart';

/// DON-WISHLIST — Daftar Favorit & Personalisasi Donatur.
class WishlistPage extends ConsumerWidget {
  const WishlistPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appStoreProvider);
    final store = ref.read(appStoreProvider.notifier);
    final currency = data.settings.currency;
    final saved = data.products.where((p) => data.wishlistIds.contains(p.id)).toList();

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: ShTopBar(
        title: 'Wishlist Favorit (${saved.length})',
        actions: [
          ShButton(
            label: 'Keranjang (${data.cartPortionsCount})',
            icon: Icons.shopping_bag_outlined,
            variant: ShButtonVariant.secondary,
            small: true,
            onPressed: () => context.push('/donor/cart'),
          ),
        ],
      ),
      body: saved.isEmpty
          ? SingleChildScrollView(
              child: StateBox(
                icon: Icons.favorite_border_rounded,
                title: 'Wishlist Masih Kosong',
                message: 'Simpan paket makanan favorit dari UMKM agar mudah didonasikan kembali kapan saja.',
                actionLabel: 'Jelajahi Katalog',
                onAction: () => context.go('/donor/discover'),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              itemCount: saved.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, i) {
                final food = saved[i];
                final umkm = data.umkmById(food.umkmId);
                return ShCard(
                  padding: const EdgeInsets.all(12),
                  onTap: () => context.push('/donor/food/${food.id}'),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FoodImage(food.image, width: 76, height: 76, radius: AppRadius.md),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(food.name, style: AppText.cardTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Hapus dari Wishlist',
                                  icon: const Icon(Icons.favorite_rounded, size: 20, color: Color(0xFFE11D48)),
                                  onPressed: () {
                                    store.toggleWishlist(food.id);
                                    showShToast(context, 'Dihapus dari Wishlist.');
                                  },
                                ),
                              ],
                            ),
                            Text(umkm?.name ?? '', style: AppText.caption.w600),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${formatCurrency(food.pricePerPortion, currency)} / porsi',
                                    style: AppText.bodySm.w800.forest.num,
                                  ),
                                ),
                                ShButton(
                                  label: '+ Keranjang',
                                  variant: ShButtonVariant.secondary,
                                  small: true,
                                  onPressed: () {
                                    if (!store.addToCart(food.id, portions: 2)) {
                                      showShToast(context, AppData.notConnectedMessage, ToastType.warning);
                                      return;
                                    }
                                    showShToast(context, '2 porsi ditambahkan ke keranjang.', ToastType.success);
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
