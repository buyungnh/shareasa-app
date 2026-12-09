import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/local_area.dart';
import '../../../shared/widgets/user_location_banner.dart';
import '../../../shared/widgets/nav_buttons.dart';
import '../../../shared/widgets/status.dart';
import '../../directory/pages/directory_pages.dart';

/// Pilihan wilayah lokal (Surabaya) & lintas kota/global (Global Reach).
const donorCities = [
  'Surabaya Pusat',
  'Surabaya Utara',
  'Surabaya Timur',
  'Surabaya Selatan',
  'Surabaya Barat',
];

const globalCities = [
  'DKI Jakarta (Nasional)',
  'Kota Bandung (Nasional)',
  'DI Yogyakarta (Nasional)',
  'Denpasar, Bali (Nasional)',
  'Singapura (Global)',
  'Kuala Lumpur, Malaysia (Global)',
];

const supportedCurrencies = ['IDR', 'USD', 'SGD', 'MYR'];

/// DON-01 — Dasbor Donatur.
class DonorHomePage extends ConsumerWidget {
  const DonorHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appStoreProvider);
    final store = ref.read(appStoreProvider.notifier);
    final prof = data.profileOf(AppRole.donor);
    final currency = data.settings.currency;
    final totalDonated = data.donations.fold<int>(0, (s, d) => s + d.totalAmount);
    final active = data.donations.where((d) => d.isActive).firstOrNull;
    // Hanya paket dari UMKM di kota profil donatur (kecuali mode global aktif).
    final foods = (data.donorFilters.globalCatalog ? data.products : data.productsIn(prof.city))
        .where((p) => p.isAvailable)
        .toList();
    final umkmGroups = groupProductsByUmkm(data, foods);
    final recommended = data.recommendedProductsForDonor(limit: 6);
    final activeVouchers = data.vouchers.where((v) => v.isAvailable).toList();

    void pickCity() => showShSheet<void>(
          context,
          title: 'Pilih Wilayah & Jangkauan',
          builder: (ctx) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('WILAYAH LOKAL (SURABAYA)', style: AppText.micro.muted),
              const SizedBox(height: 8),
              for (final c in [if (!donorCities.contains(prof.city) && !globalCities.contains(prof.city) && prof.city.isNotEmpty) prof.city, ...donorCities]) ...[
                OptionCard(
                  selected: c == prof.city,
                  title: c,
                  onTap: () {
                    store.setDonorCity(c);
                    store.updateDonorFilters((f) => f.copyWith(globalCatalog: false));
                    Navigator.of(ctx).pop();
                    showShToast(context, 'Wilayah diubah ke $c', ToastType.success);
                  },
                ),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 8),
              Text('LINTAS KOTA & INTERNASIONAL (GLOBAL REACH)', style: AppText.micro.muted),
              const SizedBox(height: 8),
              for (final c in globalCities) ...[
                OptionCard(
                  selected: c == prof.city,
                  title: c,
                  subtitle: 'Menampilkan seluruh mitra UMKM & kurir nasional/internasional',
                  onTap: () {
                    store.setDonorCity(c);
                    store.updateDonorFilters((f) => f.copyWith(globalCatalog: true));
                    Navigator.of(ctx).pop();
                    showShToast(context, 'Jangkauan global aktif untuk $c', ToastType.success);
                  },
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        );

    void pickCurrency() => showShSheet<void>(
          context,
          title: 'Pilih Mata Uang (Global Reach)',
          builder: (ctx) => Column(
            children: [
              for (final cur in supportedCurrencies) ...[
                OptionCard(
                  selected: cur == currency,
                  title: cur,
                  subtitle: switch (cur) {
                    'USD' => 'Dolar Amerika Serikat (\$)',
                    'SGD' => 'Dolar Singapura (S\$)',
                    'MYR' => 'Ringgit Malaysia (RM)',
                    _ => 'Rupiah Indonesia (Rp)',
                  },
                  onTap: () {
                    store.setCurrency(cur);
                    Navigator.of(ctx).pop();
                    showShToast(context, 'Mata uang diubah ke $cur', ToastType.success);
                  },
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.bgApp,
        body: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              HeroForest(
                padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 8, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 215),
                              child: LocationPill(label: prof.city, onTap: pickCity),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        InkWell(
                          onTap: pickCurrency,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                            decoration: BoxDecoration(
                              color: const Color(0x24FFFFFF),
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                              border: Border.all(color: const Color(0x24FFFFFF)),
                            ),
                            child: Text(currency, style: AppText.micro.w700.white),
                          ),
                        ),
                        const SizedBox(width: 6),
                        const CartIconButton(glass: true),
                        const SizedBox(width: 6),
                        const ChatInboxButton(glass: true),
                        const SizedBox(width: 6),
                        const NotificationBellButton(glass: true),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'HALO, ${prof.name.split(' ').first.toUpperCase()}',
                                style: AppText.micro.copyWith(color: AppColors.orange500, letterSpacing: 0.66),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'JEMBATANI KEBAIKAN & BERBAGI PANGAN',
                                style: AppText.title.w800.white.copyWith(height: 1.22),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Bantu UMKM lokal salurkan makanan bergizi hari ini.',
                                style: AppText.caption.copyWith(color: const Color(0xC7FFFFFF)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        const SizedBox(
                          width: 118,
                          height: 94,
                          child: FoodImage(
                            'assets/images/food/hero_sharing.svg',
                            fit: BoxFit.contain,
                            background: Colors.transparent,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ImpactStrip(
                      amount: prof.hideBalance ? 'Rp •••••••' : formatCurrency(totalDonated, currency),
                      hidden: prof.hideBalance,
                      onToggle: store.toggleHideBalance,
                      points: prof.points,
                      tier: prof.tier,
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: QuickTile(
                            icon: Icons.card_giftcard_rounded,
                            iconColor: const Color(0xFFC24155),
                            label: 'Donasi Makanan',
                            bg: AppColors.tileRose,
                            onTap: () => context.push('/donor/donate/new'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: QuickTile(
                            icon: Icons.calculate_outlined,
                            iconColor: AppColors.orange600,
                            label: 'Tunaikan Fidyah',
                            bg: AppColors.tileAmber,
                            onTap: () => context.go('/donor/fidyah'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: QuickTile(
                            icon: Icons.local_shipping_outlined,
                            label: 'Lacak Donasi',
                            bg: AppColors.tileMint,
                            onTap: () => active != null
                                ? context.push('/donor/donation/${active.id}/track')
                                : context.go('/donor/history'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: ShButton(
                            label: 'Wishlist (${data.wishlistIds.length})',
                            icon: Icons.favorite_outline_rounded,
                            variant: ShButtonVariant.secondary,
                            small: true,
                            block: true,
                            onPressed: () => context.push('/donor/wishlist'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ShButton(
                            label: 'Komunitas (${data.communityPosts.length})',
                            icon: Icons.groups_outlined,
                            variant: ShButtonVariant.secondary,
                            small: true,
                            block: true,
                            onPressed: () => context.push('/community'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const DirectoryEntryCard(),
                    if (active != null) ...[
                      const SizedBox(height: 20),
                      ShCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(child: Text('Donasi Berlangsung', style: AppText.caption.w700.withColor(AppColors.textPrimary))),
                                donationBadge(active.status),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(active.foodName, style: AppText.cardTitle),
                            const SizedBox(height: 4),
                            Text('${active.umkmName} · ${active.portions} porsi', style: AppText.caption),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: ShButton(
                                    label: 'Lacak Live',
                                    icon: Icons.navigation_outlined,
                                    variant: ShButtonVariant.sage,
                                    small: true,
                                    block: true,
                                    onPressed: () => context.push('/donor/donation/${active.id}/track'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                ShButton(
                                  label: 'Chat UMKM',
                                  icon: Icons.chat_bubble_outline_rounded,
                                  variant: ShButtonVariant.secondary,
                                  small: true,
                                  onPressed: () => context.push('/chat/${active.id}?channel=donor_umkm'),
                                ),
                              ],
                            ),
                            if (active.hasBeneficiary) ...[
                              const SizedBox(height: 8),
                              ShButton(
                                label: 'Chat Penerima (${active.beneficiaryName})',
                                icon: Icons.chat_bubble_outline_rounded,
                                variant: ShButtonVariant.outline,
                                small: true,
                                block: true,
                                onPressed: () => context.push('/chat/${active.id}?channel=donor_beneficiary'),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                    // Jarak ke UMKM dari lokasi GPS pengguna (seperti aplikasi pesan-antar).
                    const UserLocationBanner(padding: EdgeInsets.only(top: 16)),
                    const SizedBox(height: 20),
                    SectionHeader(
                      title: 'UMKM Pilihan (${umkmGroups.length})',
                      linkLabel: 'Lihat Semua',
                      onLink: () => context.go('/donor/discover'),
                    ),
                  ],
                ),
              ),
              if (umkmGroups.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: [
                      NoLocalUmkmBox(location: prof.city),
                      const SizedBox(height: 10),
                      ShButton(
                        label: 'Jelajahi Semua Mitra Nasional',
                        icon: Icons.public_rounded,
                        variant: ShButtonVariant.secondary,
                        small: true,
                        onPressed: () {
                          store.updateDonorFilters((f) => f.copyWith(globalCatalog: true));
                          context.go('/donor/discover');
                        },
                      ),
                    ],
                  ),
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
                          onTap: () => context.push('/donor/umkm/${g.umkm.id}'),
                        ),
                        if (g != umkmGroups.last) const SizedBox(width: 12),
                      ],
                    ],
                  ),
                ),
              if (recommended.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
                  child: SectionHeader(
                    title: 'Rekomendasi Untuk Anda',
                    linkLabel: 'Semua Menu',
                    onLink: () {
                      store.updateDonorFilters((f) => f.copyWith(viewMode: 'products'));
                      context.go('/donor/discover');
                    },
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      for (final food in recommended) ...[
                        SizedBox(
                          width: 224,
                          child: Stack(
                            children: [
                              FeaturedFoodCard(
                                food: food,
                                umkm: data.umkmById(food.umkmId),
                                onTap: () => context.push('/donor/food/${food.id}'),
                              ),
                              Positioned(
                                top: 8,
                                right: 8,
                                child: InkWell(
                                  onTap: () => store.toggleWishlist(food.id),
                                  child: Container(
                                    width: 30,
                                    height: 30,
                                    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                                    child: Icon(
                                      data.isWishlisted(food.id) ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                      size: 16,
                                      color: data.isWishlisted(food.id) ? const Color(0xFFE11D48) : AppColors.textMuted,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (food != recommended.last) const SizedBox(width: 12),
                      ],
                    ],
                  ),
                ),
              ],
              if (activeVouchers.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
                  child: SectionHeader(title: 'Promo & Voucher Berbagi'),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      for (final v in activeVouchers) ...[
                        SizedBox(
                          width: 220,
                          child: ShCard(
                            soft: true,
                            padding: const EdgeInsets.all(12),
                            onTap: () {
                              Clipboard.setData(ClipboardData(text: v.code));
                              showShToast(context, 'Kode ${v.code} disalin! Gunakan di checkout.', ToastType.success);
                            },
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    StatusBadge(v.code, tone: BadgeTone.orange),
                                    const Spacer(),
                                    const Icon(Icons.copy_rounded, size: 14, color: AppColors.forest700),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(v.title, style: AppText.bodySm.w700, maxLines: 1, overflow: TextOverflow.ellipsis),
                                const SizedBox(height: 2),
                                Text(v.description, style: AppText.micro.muted, maxLines: 2, overflow: TextOverflow.ellipsis),
                              ],
                            ),
                          ),
                        ),
                        if (v != activeVouchers.last) const SizedBox(width: 10),
                      ],
                    ],
                  ),
                ),
              ],
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                child: OverlayBanner(
                  image: 'assets/images/food/food_fidyah_box.svg',
                  badge: 'Program Fidyah',
                  title: 'Hitung Fidyah Otomatis',
                  subtitle: 'Salurkan kewajiban Fidyah menjadi paket makanan bergizi lewat UMKM lokal.',
                  onTap: () => context.push('/donor/fidyah/calculator'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// `.location-pill` di header gelap.
class LocationPill extends StatelessWidget {
  const LocationPill({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0x24FFFFFF),
      shape: const StadiumBorder(side: BorderSide(color: Color(0x24FFFFFF))),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 18,
                height: 18,
                decoration: const BoxDecoration(color: AppColors.orange500, shape: BoxShape.circle),
                child: const Icon(Icons.location_on_rounded, size: 11, color: AppColors.brown900),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  style: AppText.caption.w600.white,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.keyboard_arrow_down_rounded, size: 15, color: AppColors.white),
            ],
          ),
        ),
      ),
    );
  }
}

/// `.impact-strip` — total kontribusi + poin & tier.
class ImpactStrip extends StatelessWidget {
  const ImpactStrip({
    super.key,
    required this.amount,
    required this.hidden,
    required this.onToggle,
    required this.points,
    required this.tier,
  });

  final String amount;
  final bool hidden;
  final VoidCallback onToggle;
  final int points;
  final String tier;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        gradient: AppColors.impactGradient,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        boxShadow: AppShadows.sm,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(child: Text(amount, style: AppText.title.white.num, overflow: TextOverflow.ellipsis)),
                    const SizedBox(width: 6),
                    InkResponse(
                      onTap: onToggle,
                      radius: 18,
                      child: Icon(
                        hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                        size: 16,
                        color: const Color(0xD9FFFFFF),
                        semanticLabel: hidden ? 'Tampilkan total' : 'Sembunyikan total',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text('Total Kontribusi Berbagi Anda', style: AppText.micro.copyWith(color: const Color(0xD6FFFFFF))),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('${formatNumber(points)} Poin', style: AppText.bodySm.w800.white.num),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.auto_awesome_outlined, size: 12, color: AppColors.forest700),
                    const SizedBox(width: 5),
                    Text(tier, style: AppText.micro.w700.forest),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// `.overlay-card` — banner bergambar dengan scrim hijau.
class OverlayBanner extends StatelessWidget {
  const OverlayBanner({
    super.key,
    required this.image,
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String image;
  final String badge;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.forest800,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 116),
          child: Stack(
            children: [
              Positioned.fill(
                child: Opacity(
                  opacity: 0.45,
                  child: FoodImage(image, background: Colors.transparent),
                ),
              ),
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0x59163B2C), Color(0xF0245B45)],
                      stops: [0, 0.55],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        // Badge panjang (jarak · kategori) dipotong "…", bukan meluber.
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: StatusBadge(badge, tone: BadgeTone.white),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(Icons.north_east_rounded, size: 18, color: AppColors.white),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(title, style: AppText.section.white),
                    const SizedBox(height: 2),
                    Text(subtitle, style: AppText.caption.copyWith(color: const Color(0xD9FFFFFF))),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
