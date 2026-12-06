import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/widgets.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/local_area.dart';
import '../../../shared/widgets/user_location_banner.dart';

const foodCategoryChips = ['Semua', 'Nasi Box', 'Sayur & Lauk', 'Mie & Bakso', 'Sarapan', 'Roti & Kue'];

/// Filter & urutkan katalog donatur — dipisah agar bisa dites.
/// Hanya paket dari UMKM di kota profil donatur.
List<FoodProduct> filterDonorFoods(AppData data, DonorFilters f) {
  var list = data.productsIn(data.profileOf(AppRole.donor).city).where((p) => p.isAvailable).toList();
  if (f.category != 'Semua') list = list.where((p) => p.category == f.category).toList();
  final q = f.query.trim().toLowerCase();
  if (q.isNotEmpty) {
    list = list.where((p) {
      final u = data.umkmById(p.umkmId);
      return p.name.toLowerCase().contains(q) ||
          (u?.name.toLowerCase().contains(q) ?? false) ||
          (u?.area.toLowerCase().contains(q) ?? false);
    }).toList();
  }
  double dist(FoodProduct p) => data.umkmById(p.umkmId)?.distanceKm ?? 999; // tanpa jarak → terakhir
  switch (f.sortBy) {
    case 'price_asc':
      list.sort((a, b) => a.pricePerPortion.compareTo(b.pricePerPortion));
    case 'nearest':
      list.sort((a, b) => dist(a).compareTo(dist(b)));
    default:
      list.sort((a, b) => b.fundedPortions.compareTo(a.fundedPortions));
  }
  return list;
}

/// DON-02 — Jelajahi Donasi Makanan.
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

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appStoreProvider);
    final store = ref.read(appStoreProvider.notifier);
    final f = data.donorFilters;
    final list = filterDonorFoods(data, f);
    final umkmGroups = groupProductsByUmkm(data, list);

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: ShTopBar(
        title: 'Jelajahi Donasi Makanan',
        back: false,
        actions: [
          ShButton(
            label: 'Peta',
            icon: Icons.map_outlined,
            variant: ShButtonVariant.secondary,
            small: true,
            onPressed: () => context.push('/map'),
          ),
          const SizedBox(width: 6),
          ShButton(
            label: 'Donasi',
            icon: Icons.add_rounded,
            small: true,
            onPressed: () => context.push('/donor/donate/new'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          ShSearchBar(
            controller: _search,
            hint: 'Cari makanan atau nama UMKM...',
            onChanged: (v) => store.updateDonorFilters((f) => f.copyWith(query: v)),
            onClear: () {
              _search.clear();
              store.updateDonorFilters((f) => f.copyWith(query: ''));
            },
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
              Expanded(child: Text('${umkmGroups.length} UMKM tersedia (${list.length} menu)', style: AppText.caption)),
              _SortMenu(
                value: f.sortBy,
                onChanged: (v) => store.updateDonorFilters((f) => f.copyWith(sortBy: v)),
              ),
            ],
          ),
          const UserLocationBanner(padding: EdgeInsets.fromLTRB(16, 12, 16, 0)),
          const SizedBox(height: 12),
          if (data.productsIn(data.profileOf(AppRole.donor).city).isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: NoLocalUmkmBox(location: data.profileOf(AppRole.donor).city),
            )
          else if (umkmGroups.isEmpty)
            StateBox(
              icon: Icons.search_rounded,
              title: 'UMKM atau Menu Tidak Ditemukan',
              message: 'Coba ubah kata kunci pencarian atau pilih kategori lain.',
              actionLabel: 'Reset Filter',
              onAction: () {
                _search.clear();
                store.updateDonorFilters((_) => const DonorFilters());
              },
            )
          else
            for (final g in umkmGroups) ...[
              UmkmListCard(
                umkm: g.umkm,
                foods: g.foods,
                onTap: () => context.push('/donor/umkm/${g.umkm.id}'),
              ),
              const SizedBox(height: 12),
            ],
        ],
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
