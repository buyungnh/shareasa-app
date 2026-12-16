import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/local_area.dart';
import '../../../shared/widgets/nav_buttons.dart';
import '../../../shared/widgets/user_location_banner.dart';

const foodCategoryChips = ['Semua', 'Nasi Box', 'Sayur & Lauk', 'Mie & Bakso', 'Sarapan', 'Roti & Kue'];

/// Filter & urutkan katalog donatur — dipisah agar bisa dites.
List<FoodProduct> filterDonorFoods(AppData data, DonorFilters f) {
  final base = f.globalCatalog
      ? data.products
      : data.productsIn(data.profileOf(AppRole.donor).city);
  var list = base.where((p) => p.isAvailable).toList();
  if (f.category != 'Semua') list = list.where((p) => p.category == f.category).toList();
  if (f.dietary != 'Semua') list = list.where((p) => p.dietary == f.dietary).toList();
  if (f.maxPrice > 0) list = list.where((p) => p.pricePerPortion <= f.maxPrice).toList();
  if (f.onlyInStock) list = list.where((p) => p.stockAvailable > 0).toList();

  final q = f.query.trim().toLowerCase();
  if (q.isNotEmpty) {
    list = list.where((p) {
      final u = data.umkmById(p.umkmId);
      return p.name.toLowerCase().contains(q) ||
          p.category.toLowerCase().contains(q) ||
          (u?.name.toLowerCase().contains(q) ?? false) ||
          (u?.area.toLowerCase().contains(q) ?? false);
    }).toList();
  }
  double dist(FoodProduct p) => data.umkmById(p.umkmId)?.distanceKm ?? 999;
  double rate(FoodProduct p) => data.umkmById(p.umkmId)?.rating ?? p.rating;
  switch (f.sortBy) {
    case 'price_asc':
      list.sort((a, b) => a.pricePerPortion.compareTo(b.pricePerPortion));
    case 'price_desc':
      list.sort((a, b) => b.pricePerPortion.compareTo(a.pricePerPortion));
    case 'rating':
      list.sort((a, b) => rate(b).compareTo(rate(a)));
    case 'nearest':
      list.sort((a, b) => dist(a).compareTo(dist(b)));
    default:
      list.sort((a, b) => b.fundedPortions.compareTo(a.fundedPortions));
  }
  // Menu dari warung yang terhubung ke akun UMKM (bisa menerima pesanan) tampil lebih dulu.
  return [
    for (final p in list) if (data.foodAcceptsOrders(p.id)) p,
    for (final p in list) if (!data.foodAcceptsOrders(p.id)) p,
  ];
}

/// DON-02 — Jelajahi Donasi Makanan (Katalog >= 15 Produk, Filter, Sort, Mode Tampilan, Responsif).
class DonorDiscoverPage extends ConsumerStatefulWidget {
  const DonorDiscoverPage({super.key});

  @override
  ConsumerState<DonorDiscoverPage> createState() => _DonorDiscoverPageState();
}

class _DonorDiscoverPageState extends ConsumerState<DonorDiscoverPage> {
  late final _search = TextEditingController(text: ref.read(appStoreProvider).donorFilters.query);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _openFilterSheet(DonorFilters f) {
    var dietary = f.dietary;
    var maxPrice = f.maxPrice;
    var onlyInStock = f.onlyInStock;
    var globalCatalog = f.globalCatalog;

    showShSheet<void>(
      context,
      title: 'Filter Lanjutan Katalog',
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Label Diet', style: AppText.bodySm.w700),
            const SizedBox(height: 8),
            ChipRow(
              options: const ['Semua', 'Halal', 'Vegetarian'],
              selected: dietary,
              onSelected: (v) => setModal(() => dietary = v),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(child: Text('Harga Maksimal / Porsi', style: AppText.bodySm.w700)),
                Text(
                  maxPrice <= 0 ? 'Semua Harga' : formatRupiah(maxPrice),
                  style: AppText.caption.w700.forest,
                ),
              ],
            ),
            Slider(
              value: maxPrice.toDouble(),
              min: 0,
              max: 50000,
              divisions: 10,
              activeColor: AppColors.forest700,
              onChanged: (v) => setModal(() => maxPrice = v.round()),
            ),
            const SizedBox(height: 6),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text('Hanya Stok Tersedia (> 0)', style: AppText.bodySm.w600),
              value: onlyInStock,
              activeTrackColor: AppColors.forest700,
              onChanged: (v) => setModal(() => onlyInStock = v),
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text('Tampilkan Semua Mitra Nasional & Global', style: AppText.bodySm.w600),
              subtitle: Text('Jangkauan lintas kota & internasional', style: AppText.micro.muted),
              value: globalCatalog,
              activeTrackColor: AppColors.forest700,
              onChanged: (v) => setModal(() => globalCatalog = v),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: ShButton(
                    label: 'Reset',
                    variant: ShButtonVariant.ghost,
                    onPressed: () {
                      ref.read(appStoreProvider.notifier).updateDonorFilters((_) => const DonorFilters());
                      Navigator.of(ctx).pop();
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ShButton(
                    label: 'Terapkan Filter',
                    onPressed: () {
                      ref.read(appStoreProvider.notifier).updateDonorFilters(
                            (prev) => prev.copyWith(
                              dietary: dietary,
                              maxPrice: maxPrice,
                              onlyInStock: onlyInStock,
                              globalCatalog: globalCatalog,
                            ),
                          );
                      Navigator.of(ctx).pop();
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appStoreProvider);
    final store = ref.read(appStoreProvider.notifier);
    final f = data.donorFilters;
    final list = filterDonorFoods(data, f);
    final umkmGroups = groupProductsByUmkm(data, list);
    final currency = data.settings.currency;
    final baseEmpty = !f.globalCatalog && data.productsIn(data.profileOf(AppRole.donor).city).isEmpty;

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: ShTopBar(
        title: 'Jelajahi Donasi Makanan',
        back: false,
        actions: [
          ShIconButton(
            key: const ValueKey('open-umkm-search'),
            icon: Icons.storefront_outlined,
            style: ShIconButtonStyle.soft,
            iconSize: 18,
            tooltip: 'Cari Warung UMKM',
            onTap: () => context.push('/donor/umkms'),
          ),
          const SizedBox(width: 6),
          ShIconButton(
            icon: Icons.favorite_outline_rounded,
            style: ShIconButtonStyle.soft,
            iconSize: 18,
            tooltip: 'Wishlist',
            onTap: () => context.push('/donor/wishlist'),
          ),
          const SizedBox(width: 6),
          const CartIconButton(),
          const SizedBox(width: 6),
          ShButton(
            label: 'Peta',
            icon: Icons.map_outlined,
            variant: ShButtonVariant.secondary,
            small: true,
            onPressed: () => context.push('/map'),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final cols = width >= 1100 ? 3 : (width >= 700 ? 2 : 1);

          Widget responsiveWrap(List<Widget> cards) {
            if (cols == 1) {
              return Column(
                children: [
                  for (final c in cards) ...[c, const SizedBox(height: 12)],
                ],
              );
            }
            const gap = 12.0;
            final cardWidth = (width - 32 - gap * (cols - 1)) / cols;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final c in cards) SizedBox(width: cardWidth, child: c),
              ],
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: [
              Row(
                children: [
                  Expanded(
                    child: ShSearchBar(
                      controller: _search,
                      hint: 'Cari makanan, kategori, atau UMKM...',
                      onChanged: (v) => store.updateDonorFilters((f) => f.copyWith(query: v)),
                      onClear: () {
                        _search.clear();
                        store.updateDonorFilters((f) => f.copyWith(query: ''));
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  ShButton(
                    label: f.activeFilterCount > 0 ? 'Filter (${f.activeFilterCount})' : 'Filter',
                    icon: Icons.tune_rounded,
                    variant: f.activeFilterCount > 0 ? ShButtonVariant.primary : ShButtonVariant.secondary,
                    small: true,
                    onPressed: () => _openFilterSheet(f),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ChipRow(
                options: foodCategoryChips,
                selected: f.category,
                onSelected: (c) => store.updateDonorFilters((f) => f.copyWith(category: c)),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${umkmGroups.length} UMKM · ${list.length} menu tersedia',
                      style: AppText.caption,
                    ),
                  ),
                  _ViewModeToggle(
                    value: f.viewMode,
                    onChanged: (m) => store.updateDonorFilters((prev) => prev.copyWith(viewMode: m)),
                  ),
                  const SizedBox(width: 8),
                  _SortMenu(
                    value: f.sortBy,
                    onChanged: (v) => store.updateDonorFilters((f) => f.copyWith(sortBy: v)),
                  ),
                ],
              ),
              const UserLocationBanner(padding: EdgeInsets.only(top: 12)),
              const SizedBox(height: 12),
              if (baseEmpty)
                Column(
                  children: [
                    NoLocalUmkmBox(location: data.profileOf(AppRole.donor).city),
                    const SizedBox(height: 12),
                    ShButton(
                      label: 'Tampilkan Semua Mitra Nasional & Global',
                      icon: Icons.public_rounded,
                      variant: ShButtonVariant.secondary,
                      onPressed: () => store.updateDonorFilters((prev) => prev.copyWith(globalCatalog: true)),
                    ),
                  ],
                )
              else if (list.isEmpty)
                StateBox(
                  icon: Icons.search_rounded,
                  title: 'UMKM atau Menu Tidak Ditemukan',
                  message: 'Coba ubah kata kunci pencarian atau reset filter Anda.',
                  actionLabel: 'Reset Filter',
                  onAction: () {
                    _search.clear();
                    store.updateDonorFilters((_) => const DonorFilters());
                  },
                )
              else if (f.viewMode == 'products')
                responsiveWrap([
                  for (final food in list)
                    _ProductCatalogCard(
                      food: food,
                      umkm: data.umkmById(food.umkmId),
                      currency: currency,
                      isWishlisted: data.isWishlisted(food.id),
                      onTap: () => context.push('/donor/food/${food.id}'),
                      onToggleWishlist: () => store.toggleWishlist(food.id),
                      onAddCart: () {
                        if (!store.addToCart(food.id, portions: 2)) {
                          showShToast(context, AppData.notConnectedMessage, ToastType.warning);
                          return;
                        }
                        showShToast(context, '2 porsi ${food.name} masuk keranjang.', ToastType.success);
                      },
                    ),
                ])
              else
                responsiveWrap([
                  for (final g in umkmGroups)
                    UmkmListCard(
                      umkm: g.umkm,
                      foods: g.foods,
                      onTap: () => context.push('/donor/umkm/${g.umkm.id}'),
                    ),
                ]),
            ],
          );
        },
      ),
    );
  }
}

class _ProductCatalogCard extends StatelessWidget {
  const _ProductCatalogCard({
    required this.food,
    required this.umkm,
    required this.currency,
    required this.isWishlisted,
    required this.onTap,
    required this.onToggleWishlist,
    required this.onAddCart,
  });

  final FoodProduct food;
  final Umkm? umkm;
  final String currency;
  final bool isWishlisted;
  final VoidCallback onTap;
  final VoidCallback onToggleWishlist;
  final VoidCallback onAddCart;

  @override
  Widget build(BuildContext context) {
    return ShCard(
      padding: const EdgeInsets.all(12),
      onTap: onTap,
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
                    InkWell(
                      onTap: onToggleWishlist,
                      child: Icon(
                        isWishlisted ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                        size: 19,
                        color: isWishlisted ? const Color(0xFFE11D48) : AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(umkm?.name ?? '', style: AppText.caption.w600, maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    StatusBadge(food.dietary, tone: BadgeTone.success),
                    StatusBadge('Stok ${food.stockAvailable}', tone: BadgeTone.forest),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${formatCurrency(food.pricePerPortion, currency)}/porsi',
                        style: AppText.bodySm.w800.forest.num,
                      ),
                    ),
                    ShButton(
                      label: '+ Keranjang',
                      variant: ShButtonVariant.secondary,
                      small: true,
                      onPressed: onAddCart,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ViewModeToggle extends StatelessWidget {
  const _ViewModeToggle({required this.value, required this.onChanged});
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final isProd = value == 'products';
    return InkWell(
      onTap: () => onChanged(isProd ? 'umkm' : 'products'),
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: AppColors.white,
          border: Border.all(color: AppColors.border, width: 1.5),
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(isProd ? Icons.restaurant_menu_rounded : Icons.storefront_outlined, size: 15, color: AppColors.forest700),
            const SizedBox(width: 5),
            Text(isProd ? 'Per Menu' : 'Per UMKM', style: AppText.micro.w700.forest),
          ],
        ),
      ),
    );
  }
}

class _SortMenu extends StatelessWidget {
  const _SortMenu({required this.value, required this.onChanged});
  final String value;
  final ValueChanged<String> onChanged;

  static const _labels = {
    'popular': 'Terpopuler',
    'price_asc': 'Harga Terendah',
    'price_desc': 'Harga Tertinggi',
    'rating': 'Rating Tertinggi',
    'nearest': 'UMKM Terdekat',
  };

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      initialValue: value,
      onSelected: onChanged,
      tooltip: 'Urutkan',
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
      color: AppColors.white,
      itemBuilder: (_) => [
        for (final e in _labels.entries)
          PopupMenuItem(value: e.key, child: Text(e.value, style: AppText.bodySm)),
      ],
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: AppColors.white,
          border: Border.all(color: AppColors.border, width: 1.5),
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_labels[value] ?? 'Terpopuler', style: AppText.caption.w600.withColor(AppColors.textPrimary)),
            const SizedBox(width: 4),
            const Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }
}
