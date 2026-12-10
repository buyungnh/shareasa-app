import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/utils/geo.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/data/sync_service.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/local_area.dart';
import '../../../shared/widgets/user_location_banner.dart';
import '../../../shared/widgets/nav_buttons.dart';
import '../../../shared/widgets/not_found.dart';
import '../../../shared/widgets/profile_avatar.dart';
import '../../../shared/widgets/status.dart';
import '../../donor/pages/donor_discover_page.dart' show foodCategoryChips;
import '../../donor/pages/donor_home_page.dart' show OverlayBanner;

/// `getFilteredFoods()` prototipe — hanya makanan aktif dengan stok > 0.
/// Hanya dari UMKM di kota profil penerima.
List<FoodProduct> filterBeneficiaryFoods(AppData data, BeneficiaryFilters f) {
  // Jarak dari lokasi GPS penerima; `null` bila lokasi penerima/toko belum diketahui.
  double? known(FoodProduct p) => data.umkmById(p.umkmId)?.distanceKm;
  double dist(FoodProduct p) => known(p) ?? 999; // tanpa jarak → urutan terakhir
  var list = data.productsIn(data.profileOf(AppRole.beneficiary).city).where((p) => p.isClaimable).toList();
  if (f.category != 'Semua') list = list.where((p) => p.category == f.category).toList();
  if (f.dietary != 'Semua') list = list.where((p) => p.dietary == f.dietary).toList();
  // Filter jarak hanya untuk toko yang jaraknya diketahui; yang belum tetap tampil.
  list = list.where((p) => (known(p) ?? 0) <= f.maxDistance).toList();
  final q = f.query.trim().toLowerCase();
  if (q.isNotEmpty) {
    list = list.where((p) {
      final u = data.umkmById(p.umkmId);
      return p.name.toLowerCase().contains(q) ||
          p.category.toLowerCase().contains(q) ||
          (u?.name.toLowerCase().contains(q) ?? false);
    }).toList();
  }
  if (f.sortBy == 'stock') {
    list.sort((a, b) => b.stockAvailable.compareTo(a.stockAvailable));
  } else {
    list.sort((a, b) => dist(a).compareTo(dist(b)));
  }
  return list;
}

/// Permintaan milik penerima yang sedang login.
List<FoodRequest> myRequests(AppData data, {bool isRemote = false}) {
  if (isRemote) return data.requests;
  final me = data.profileOf(AppRole.beneficiary);
  return data.requests.where((r) => r.beneficiaryName == me.name).toList();
}

/// PEN-01 — Dasbor Penerima.
class BeneficiaryHomePage extends ConsumerWidget {
  const BeneficiaryHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appStoreProvider);
    final isRemote = ref.watch(syncEnabledProvider);
    final store = ref.read(appStoreProvider.notifier);
    final prof = data.profileOf(AppRole.beneficiary);
    final active = myRequests(data, isRemote: isRemote).where((r) => r.isActive).firstOrNull;
    final available = data.productsIn(prof.city).where((p) => p.isClaimable).toList();
    final umkmGroups = groupProductsByUmkm(data, available);
    final nameParts = prof.name.split(' ');
    final greetName = nameParts.length > 1 && (nameParts.first == 'Bapak' || nameParts.first == 'Ibu')
        ? nameParts[1]
        : nameParts.first;

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          Container(
            padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 14, 16, 10),
            decoration: const BoxDecoration(
              color: AppColors.white,
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                ProfileAvatar(
                  initials: initialsOf(prof.name),
                  imageUrl: prof.avatarUrl,
                  size: 42,
                  backgroundColor: AppColors.forest700,
                  foregroundColor: AppColors.white,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.location_on_outlined, size: 12, color: AppColors.forest700),
                          const SizedBox(width: 4),
                          Flexible(child: Text(prof.city, style: AppText.caption, overflow: TextOverflow.ellipsis)),
                        ],
                      ),
                      Text('Halo, $greetName', style: AppText.cardTitle),
                    ],
                  ),
                ),
                ShIconButton(
                  icon: Icons.search_rounded,
                  style: ShIconButtonStyle.soft,
                  iconSize: 18,
                  tooltip: 'Cari',
                  onTap: () => context.push('/beneficiary/search'),
                ),
                const SizedBox(width: 4),
                const ChatInboxButton(),
                const SizedBox(width: 4),
                const NotificationBellButton(),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: AppColors.bannerGradient,
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const StatusBadge('Gratis & Layak Konsumsi', tone: BadgeTone.white),
                            const SizedBox(height: 8),
                            Text(
                              'Setiap Makanan Berarti. Ambil Paket Bergizi Terdekat!',
                              style: AppText.section.white,
                            ),
                            const SizedBox(height: 12),
                            ShButton(
                              label: 'Lihat Katalog (${available.length})',
                              variant: ShButtonVariant.accent,
                              small: true,
                              onPressed: () => context.go('/beneficiary/catalog'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      const FoodImage(
                        'assets/images/food/food_nasi_ayam.svg',
                        width: 94,
                        height: 80,
                        radius: 14,
                      ),
                    ],
                  ),
                ),
                if (active != null) ...[
                  const SizedBox(height: 20),
                  ShCard(
                    color: AppColors.sage50,
                    borderColor: AppColors.sage400,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text('Permintaan Aktif Anda', style: AppText.caption.w700.forest)),
                            requestBadge(active.status),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text('${active.foodName} (${active.portions} porsi)', style: AppText.cardTitle),
                        const SizedBox(height: 4),
                        Text('${active.umkmName} · ${active.pickupSlot}', style: AppText.caption),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: ShButton(
                                label: 'Info Pengambilan',
                                icon: Icons.qr_code_2_rounded,
                                small: true,
                                block: true,
                                onPressed: () => context.push('/beneficiary/request/${active.id}/pickup'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            ShButton(
                              label: 'Status',
                              variant: ShButtonVariant.outline,
                              small: true,
                              onPressed: () => context.push('/beneficiary/request/${active.id}/status'),
                            ),
                            const SizedBox(width: 8),
                            ShIconButton(
                              icon: Icons.chat_bubble_outline_rounded,
                              style: ShIconButtonStyle.soft,
                              iconSize: 18,
                              tooltip: 'Chat UMKM',
                              onTap: () => context.push('/chat/${active.id}?channel=umkm_beneficiary'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final c in foodCategoryChips.skip(1)) ...[
                        ShChip(
                          label: c,
                          active: false,
                          onTap: () {
                            store.updateBeneficiaryFilters((f) => f.copyWith(category: c));
                            context.go('/beneficiary/catalog');
                          },
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const UserLocationBanner(padding: EdgeInsets.only(top: 16)),
                const SizedBox(height: 20),
                SectionHeader(
                  title: 'UMKM Tersedia Hari Ini (${umkmGroups.length})',
                  linkLabel: 'Lihat Semua',
                  onLink: () => context.go('/beneficiary/catalog'),
                ),
              ],
            ),
          ),
          if (data.umkmsIn(prof.city).isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: NoLocalUmkmBox(location: prof.city),
            )
          else if (umkmGroups.isEmpty)
            const StateBox(
              icon: Icons.restaurant_rounded,
              title: 'Belum Ada Makanan',
              message: 'Mitra UMKM belum membuka paket hari ini. Coba lagi nanti.',
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final g in umkmGroups) ...[
                    UmkmFeaturedCard(
                      umkm: g.umkm,
                      foods: g.foods,
                      mode: FoodListMode.beneficiary,
                      onTap: () => context.push('/beneficiary/umkm/${g.umkm.id}'),
                    ),
                    if (g != umkmGroups.last) const SizedBox(width: 12),
                  ],
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeader(title: 'Mitra UMKM Terdekat'),
                for (final u in ([...data.umkmsIn(prof.city)]..sort((a, b) => (a.distanceKm ?? 999).compareTo(b.distanceKm ?? 999))).take(2)) ...[
                  OverlayBanner(
                    image: u.image,
                    badge: [?formatDistanceOrNull(u.distanceKm), u.category].join(' · '),
                    title: u.name,
                    subtitle: '${u.area} · ${u.openHours}',
                    onTap: () => context.push('/beneficiary/umkm/${u.id}'),
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// PEN-02 — Katalog Makanan Gratis.
class BeneficiaryCatalogPage extends ConsumerWidget {
  const BeneficiaryCatalogPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appStoreProvider);
    final store = ref.read(appStoreProvider.notifier);
    final f = data.beneficiaryFilters;
    final list = filterBeneficiaryFoods(data, f);
    final umkmGroups = groupProductsByUmkm(data, list);
    final count = f.activeCount;

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: ShTopBar(
        title: 'Katalog Makanan Gratis',
        back: false,
        actions: [
          ShButton(
            label: count > 0 ? 'Filter ($count)' : 'Filter',
            icon: Icons.tune_rounded,
            variant: ShButtonVariant.secondary,
            small: true,
            onPressed: () => context.push('/beneficiary/filters'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          ShSearchBar(
            hint: f.query.isNotEmpty ? f.query : 'Cari nasi kotak, sayur, roti, atau UMKM...',
            onTap: () => context.push('/beneficiary/search'),
          ),
          const SizedBox(height: 12),
          ChipRow(
            options: foodCategoryChips,
            selected: f.category,
            onSelected: (c) => store.updateBeneficiaryFilters((f) => f.copyWith(category: c)),
          ),
          const SizedBox(height: 12),
          Text.rich(
            TextSpan(
              style: AppText.caption,
              children: [
                const TextSpan(text: 'Menampilkan '),
                TextSpan(text: '${umkmGroups.length} UMKM', style: AppText.caption.w700.withColor(AppColors.textPrimary)),
                TextSpan(text: ' (${list.length} menu siap diambil)'),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (data.umkmsIn(data.profileOf(AppRole.beneficiary).city).isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: NoLocalUmkmBox(location: data.profileOf(AppRole.beneficiary).city),
            )
          else if (umkmGroups.isEmpty)
            StateBox(
              icon: Icons.restaurant_rounded,
              title: 'Tidak Ada UMKM Sesuai Filter',
              message: 'Coba longgarkan filter jarak atau kategori untuk melihat UMKM lain.',
              actionLabel: 'Reset Filter',
              onAction: () => store.updateBeneficiaryFilters(
                (f) => f.copyWith(query: '', category: 'Semua', dietary: 'Semua', maxDistance: 10),
              ),
            )
          else
            for (final g in umkmGroups) ...[
              UmkmListCard(
                umkm: g.umkm,
                foods: g.foods,
                mode: FoodListMode.beneficiary,
                onTap: () => context.push('/beneficiary/umkm/${g.umkm.id}'),
              ),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}

/// PEN-03 — Cari Makanan (live + pencarian terakhir).
class BeneficiarySearchPage extends ConsumerStatefulWidget {
  const BeneficiarySearchPage({super.key});

  @override
  ConsumerState<BeneficiarySearchPage> createState() => _BeneficiarySearchPageState();
}

class _BeneficiarySearchPageState extends ConsumerState<BeneficiarySearchPage> {
  late final _ctrl = TextEditingController(text: ref.read(appStoreProvider).beneficiaryFilters.query);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _setQuery(String q) {
    _ctrl.text = q;
    ref.read(appStoreProvider.notifier).updateBeneficiaryFilters((f) => f.copyWith(query: q));
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appStoreProvider);
    final store = ref.read(appStoreProvider.notifier);
    final f = data.beneficiaryFilters;
    final results = filterBeneficiaryFoods(data, f);

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Cari Makanan'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          ShSearchBar(
            controller: _ctrl,
            autofocus: true,
            hint: 'Ketik nama makanan atau warung...',
            onChanged: (v) => store.updateBeneficiaryFilters((f) => f.copyWith(query: v)),
            onSubmitted: store.addRecentSearch,
            onClear: () => _setQuery(''),
          ),
          if (f.query.isEmpty && f.recentSearches.isNotEmpty) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: Text('Pencarian Terakhir', style: AppText.caption.w700)),
                ShTextLink(
                  'Hapus',
                  color: AppColors.textMuted,
                  style: AppText.micro,
                  onTap: () => store.updateBeneficiaryFilters((f) => f.copyWith(recentSearches: [])),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final term in f.recentSearches)
                  ShChip(label: term, active: false, onTap: () => _setQuery(term)),
              ],
            ),
          ],
          const SizedBox(height: 16),
          Text('${results.length} hasil ditemukan', style: AppText.caption),
          const SizedBox(height: 12),
          if (results.isEmpty)
            StateBox(
              icon: Icons.search_rounded,
              title: 'Tidak Ditemukan',
              message: 'Tidak ada makanan yang cocok dengan "${f.query}".',
            )
          else
            for (final food in results) ...[
              FoodListCard(
                food: food,
                umkm: data.umkmById(food.umkmId),
                mode: FoodListMode.beneficiary,
                onTap: () {
                  store.addRecentSearch(f.query);
                  context.push('/beneficiary/food/${food.id}');
                },
              ),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}

/// PEN-04 — Filter Makanan.
class BeneficiaryFiltersPage extends ConsumerWidget {
  const BeneficiaryFiltersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appStoreProvider);
    final store = ref.read(appStoreProvider.notifier);
    final f = data.beneficiaryFilters;
    final count = filterBeneficiaryFoods(data, f).length;

    Widget chips<T>(List<T> options, T selected, String Function(T) label, void Function(T) onTap) => Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final o in options) ShChip(label: label(o), active: o == selected, onTap: () => onTap(o)),
          ],
        );

    Widget section(String title, Widget child) => Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [Text(title, style: AppText.cardTitle), const SizedBox(height: 8), child],
          ),
        );

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: ShTopBar(
        title: 'Filter Makanan',
        actions: [
          ShTextLink(
            'Reset',
            style: AppText.caption,
            onTap: () => store.updateBeneficiaryFilters(
              (f) => f.copyWith(category: 'Semua', dietary: 'Semua', maxDistance: 10, sortBy: 'nearest'),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          section(
            'Kategori Makanan',
            chips<String>(foodCategoryChips, f.category, (c) => c,
                (c) => store.updateBeneficiaryFilters((f) => f.copyWith(category: c))),
          ),
          section(
            'Preferensi Diet / Halal',
            chips<String>(const ['Semua', 'Halal', 'Vegetarian'], f.dietary, (d) => d,
                (d) => store.updateBeneficiaryFilters((f) => f.copyWith(dietary: d))),
          ),
          section(
            'Jarak Maksimal dari Lokasi Anda',
            chips<double>(const [1, 2, 3, 5, 10], f.maxDistance, (km) => '≤ ${km.toInt()} km',
                (km) => store.updateBeneficiaryFilters((f) => f.copyWith(maxDistance: km))),
          ),
          section(
            'Urutkan Berdasarkan',
            Column(
              children: [
                OptionCard(
                  selected: f.sortBy == 'nearest',
                  title: 'Lokasi UMKM Terdekat',
                  onTap: () => store.updateBeneficiaryFilters((f) => f.copyWith(sortBy: 'nearest')),
                ),
                const SizedBox(height: 8),
                OptionCard(
                  selected: f.sortBy == 'stock',
                  title: 'Stok Porsi Terbanyak',
                  onTap: () => store.updateBeneficiaryFilters((f) => f.copyWith(sortBy: 'stock')),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: StickyFooter(
        child: ShButton(
          label: 'Terapkan Filter ($count hasil)',
          block: true,
          onPressed: () => context.go('/beneficiary/catalog'),
        ),
      ),
    );
  }
}

/// PEN-05 — Detail Makanan (tampilan penerima).
class BeneficiaryFoodDetailPage extends ConsumerWidget {
  const BeneficiaryFoodDetailPage({super.key, required this.foodId});
  final String foodId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appStoreProvider);
    final food = data.foodById(foodId);
    if (food == null) {
      return const NotFoundScaffold(
        title: 'Detail Makanan',
        heading: 'Makanan Tidak Ditemukan',
        message: 'Paket makanan tidak tersedia.',
        icon: Icons.restaurant_rounded,
      );
    }
    final umkm = data.umkmById(food.umkmId);
    final canRequest = food.isClaimable;

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Detail Makanan'),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          SizedBox(
            height: 200,
            child: Stack(
              fit: StackFit.expand,
              children: [
                FoodImage(food.image, background: AppColors.cream100),
                Positioned(
                  left: 16,
                  bottom: 12,
                  child: Row(
                    children: [
                      StatusBadge(food.category, tone: BadgeTone.white),
                      const SizedBox(width: 6),
                      StatusBadge('Gratis · ${food.stockAvailable} Porsi', tone: BadgeTone.success),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(food.name, style: AppText.title),
                const SizedBox(height: 4),
                Text.rich(
                  TextSpan(
                    style: AppText.caption,
                    children: [
                      const TextSpan(text: 'Layak konsumsi hingga '),
                      TextSpan(text: food.expiryTime, style: AppText.caption.w700.withColor(AppColors.textPrimary)),
                      TextSpan(text: ' · Label ${food.dietary}'),
                    ],
                  ),
                ),
                if (umkm != null) ...[
                  const SizedBox(height: 16),
                  ShCard(
                    padding: const EdgeInsets.all(12),
                    onTap: () => context.push('/beneficiary/umkm/${umkm.id}'),
                    child: Row(
                      children: [
                        const IconBox(icon: Icons.storefront_outlined),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(umkm.name, style: AppText.cardTitle),
                              const SizedBox(height: 4),
                              Text([umkm.address, if (formatDistanceOrNull(umkm.distanceKm) case final d?) '($d)'].join(' '), style: AppText.caption),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                ShCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Informasi Pengambilan', style: AppText.cardTitle),
                      const SizedBox(height: 8),
                      Text(food.description, style: AppText.bodySm.secondary),
                      const Divider(height: 24),
                      KvRow(label: 'Jadwal Pengambilan', value: food.pickupWindow),
                      const KvRow(label: 'Batas Permintaan', value: 'Maks. 3 porsi / permintaan'),
                      KvRow(
                        label: 'Biaya',
                        value: 'Rp 0 (Gratis)',
                        valueStyle: AppText.bodySm.w700.success,
                        last: true,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: StickyFooter(
        child: ShButton(
          label: canRequest ? 'Ajukan Permintaan Makanan' : 'Stok Hari Ini Habis',
          block: true,
          onPressed: canRequest
              ? () {
                  ref.read(appStoreProvider.notifier).updateRequestDraft(
                        (d) => d.copyWith(foodId: food.id, portions: 1),
                      );
                  context.push('/beneficiary/request/new');
                }
              : null,
        ),
      ),
    );
  }
}
