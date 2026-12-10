import 'package:flutter/material.dart';

import '../../core/utils/formatters.dart';
import '../../core/utils/geo.dart';
import '../../core/widgets/widgets.dart';
import '../models/models.dart';
import '../state/app_store.dart';
import 'online_badge.dart';
import 'status.dart';

/// Kelompokkan daftar menu per UMKM (1 entri per warung) dengan urutan tetap
/// mengikuti hasil filter/pengurutan (terdekat, termurah, terpopuler).
List<({Umkm umkm, List<FoodProduct> foods})> groupProductsByUmkm(
  AppData data,
  List<FoodProduct> products,
) {
  final order = <String>[];
  final byUmkm = <String, List<FoodProduct>>{};
  for (final p in products) {
    final u = data.umkmById(p.umkmId);
    if (u == null) continue;
    if (!byUmkm.containsKey(u.id)) {
      order.add(u.id);
      byUmkm[u.id] = [];
    }
    byUmkm[u.id]!.add(p);
  }
  return [
    for (final id in order) (umkm: data.umkmById(id)!, foods: byUmkm[id]!),
  ];
}

/// Ringkas nama wilayah UMKM agar tampil rapi sebagai pembeda antar tempat
/// (mis. "Keputih, Sukolilo, Surabaya" → "Keputih, Sukolilo").
String shortAreaOf(Umkm? umkm) {
  final raw = (umkm?.area ?? '').trim();
  if (raw.isEmpty) return '';
  final parts = raw.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  if (parts.length > 1 && parts.last.toLowerCase() == 'surabaya') {
    return parts.sublist(0, parts.length - 1).join(', ');
  }
  return raw;
}

/// Kartu horizontal 1 UMKM (ala GoFood/ShopeeFood): ketuk untuk membuka daftar menu warung.
class UmkmFeaturedCard extends StatelessWidget {
  const UmkmFeaturedCard({
    super.key,
    required this.umkm,
    required this.foods,
    required this.onTap,
    this.mode = FoodListMode.donor,
  });

  final Umkm umkm;
  final List<FoodProduct> foods;
  final VoidCallback onTap;
  final FoodListMode mode;

  @override
  Widget build(BuildContext context) {
    final area = shortAreaOf(umkm);
    final dist = formatDistanceOrNull(umkm.distanceKm);
    final locLine = [if (area.isNotEmpty) area, ?dist].join(' · ');
    final minPrice = foods.isEmpty
        ? 0
        : foods.map((f) => f.pricePerPortion).reduce((a, b) => a < b ? a : b);
    final totalStock = foods.fold<int>(0, (s, f) => s + f.stockAvailable);
    final menuPreview = foods.map((f) => f.name).take(2).join(', ');

    return SizedBox(
      width: 234,
      child: ShCard(
        padding: EdgeInsets.zero,
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 122,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  FoodImage(umkm.image),
                  if (umkm.category.isNotEmpty)
                    Positioned(top: 8, left: 8, child: StatusBadge(umkm.category, tone: BadgeTone.white)),
                  if (umkm.rating > 0)
                    Positioned(top: 8, right: 8, child: StatusBadge('★ ${umkm.rating}', tone: BadgeTone.white)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(umkm.name, style: AppText.cardTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                      const SizedBox(width: 6),
                      UmkmOnlineBadge(umkm: umkm, small: true),
                    ],
                  ),
                  if (locLine.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined, size: 12, color: AppColors.forest700),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            locLine,
                            style: AppText.micro.muted,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (menuPreview.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      menuPreview,
                      style: AppText.micro.secondary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${foods.length} menu tersedia',
                          style: AppText.micro.w700.forest,
                        ),
                      ),
                      Text(
                        mode == FoodListMode.beneficiary
                            ? '$totalStock porsi'
                            : 'Mulai ${formatRupiah(minPrice)}',
                        style: AppText.micro.w700.orange.num,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Baris daftar 1 UMKM (ala GoFood/ShopeeFood): ketuk untuk masuk dan melihat seluruh menu warung.
class UmkmListCard extends StatelessWidget {
  const UmkmListCard({
    super.key,
    required this.umkm,
    required this.foods,
    required this.onTap,
    this.mode = FoodListMode.donor,
  });

  final Umkm umkm;
  final List<FoodProduct> foods;
  final VoidCallback onTap;
  final FoodListMode mode;

  @override
  Widget build(BuildContext context) {
    final area = shortAreaOf(umkm);
    final dist = formatDistanceOrNull(umkm.distanceKm);
    final locLine = [if (area.isNotEmpty) area, ?dist].join(' · ');
    final minPrice = foods.isEmpty
        ? 0
        : foods.map((f) => f.pricePerPortion).reduce((a, b) => a < b ? a : b);
    final totalStock = foods.fold<int>(0, (s, f) => s + f.stockAvailable);
    final menuPreview = foods.map((f) => f.name).take(3).join(' · ');

    return ShCard(
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FoodImage(umkm.image, width: 78, height: 78, radius: AppRadius.md),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(umkm.name, style: AppText.cardTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    const SizedBox(width: 6),
                    UmkmOnlineBadge(umkm: umkm, small: true),
                    if (umkm.rating > 0) ...[
                      const SizedBox(width: 6),
                      StatusBadge('★ ${umkm.rating}', tone: BadgeTone.forest),
                    ],
                  ],
                ),
                if (locLine.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined, size: 12, color: AppColors.forest700),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          locLine,
                          style: AppText.micro.muted,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
                if (menuPreview.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    '${foods.length} menu: $menuPreview',
                    style: AppText.micro.secondary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.schedule_rounded, size: 12, color: AppColors.textMuted),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        umkm.openHours.isEmpty ? umkm.category : umkm.openHours,
                        style: AppText.micro.muted,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (mode == FoodListMode.beneficiary)
                      StatusBadge(
                        '$totalStock porsi',
                        tone: totalStock > 0 ? BadgeTone.success : BadgeTone.neutral,
                      )
                    else
                      Text.rich(
                        TextSpan(
                          text: 'Mulai ',
                          style: AppText.micro.muted,
                          children: [
                            TextSpan(text: formatRupiah(minPrice), style: AppText.bodySm.w800.forest.num),
                          ],
                        ),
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

/// `Cards.featuredFood` — kartu horizontal 224px dengan progress pendanaan.
class FeaturedFoodCard extends StatelessWidget {
  const FeaturedFoodCard({super.key, required this.food, this.umkm, required this.onTap});

  final FoodProduct food;
  final Umkm? umkm;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final area = shortAreaOf(umkm);
    final dist = formatDistanceOrNull(umkm?.distanceKm);
    final locLine = [if (area.isNotEmpty) area, ?dist].join(' · ');

    return SizedBox(
      width: 224,
      child: ShCard(
        padding: EdgeInsets.zero,
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 118,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  FoodImage(food.image),
                  Positioned(top: 8, left: 8, child: StatusBadge(food.category, tone: BadgeTone.white)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(food.name, style: AppText.cardTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 3),
                  Text(umkm?.name ?? '', style: AppText.caption.w600, maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (locLine.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined, size: 11, color: AppColors.textMuted),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            locLine,
                            style: AppText.micro.muted,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 8),
                  ShProgressBar(value: food.fundingProgress),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${food.fundedPortions}/${food.targetPortions} Porsi',
                          style: AppText.micro.forest.num,
                        ),
                      ),
                      Text(formatRupiah(food.pricePerPortion), style: AppText.micro.orange.num),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// `Cards.miniCatalogFood` — kartu 148px dengan footer hijau tua.
class CatalogMiniCard extends StatelessWidget {
  const CatalogMiniCard({super.key, required this.food, this.umkm, required this.onTap});

  final FoodProduct food;
  final Umkm? umkm;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final area = shortAreaOf(umkm);
    final dist = formatDistanceOrNull(umkm?.distanceKm);
    return SizedBox(
      width: 148,
      child: ShCard(
        padding: EdgeInsets.zero,
        onTap: onTap,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
              child: Column(
                children: [
                  StatusBadge(food.category),
                  const SizedBox(height: 6),
                  FoodImage(food.image, height: 82, width: double.infinity, radius: AppRadius.sm),
                ],
              ),
            ),
            Container(
              width: double.infinity,
              color: AppColors.forest700,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    food.name,
                    style: AppText.caption.w700.white,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (area.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      area,
                      style: AppText.micro.copyWith(color: const Color(0xB8FFFFFF), fontSize: 10),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 2),
                  Text(
                    ['${food.stockAvailable} porsi', ?dist].join(' · '),
                    style: AppText.micro.copyWith(color: const Color(0xD1FFFFFF)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum FoodListMode { donor, beneficiary, umkm }

/// `Cards.foodListItem` — baris list dengan thumbnail 68px.
class FoodListCard extends StatelessWidget {
  const FoodListCard({
    super.key,
    required this.food,
    this.umkm,
    required this.onTap,
    this.mode = FoodListMode.donor,
  });

  final FoodProduct food;
  final Umkm? umkm;
  final VoidCallback onTap;
  final FoodListMode mode;

  @override
  Widget build(BuildContext context) {
    final area = shortAreaOf(umkm);
    final dist = formatDistanceOrNull(umkm?.distanceKm);
    final locLine = [if (area.isNotEmpty) area, ?dist].join(' · ');

    final Widget meta = switch (mode) {
      FoodListMode.donor => Text.rich(
          TextSpan(
            text: formatRupiah(food.pricePerPortion),
            style: AppText.bodySm.w800.forest.num,
            children: [TextSpan(text: '/porsi', style: AppText.caption)],
          ),
        ),
      FoodListMode.beneficiary => StatusBadge(
          '${food.stockAvailable} porsi',
          tone: food.stockAvailable > 0 ? BadgeTone.success : BadgeTone.neutral,
        ),
      FoodListMode.umkm => StatusBadge(
          food.isAvailable ? 'Aktif' : 'Nonaktif',
          tone: food.isAvailable && food.stockAvailable > 0 ? BadgeTone.success : BadgeTone.neutral,
        ),
    };

    return ShCard(
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Row(
        children: [
          FoodImage(food.image, width: 72, height: 72, radius: AppRadius.md),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(food.name, style: AppText.cardTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    if (mode != FoodListMode.donor) ...[const SizedBox(width: 8), meta],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  umkm?.name ?? '',
                  style: AppText.caption.w600,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (locLine.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined, size: 12, color: AppColors.forest700),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          locLine,
                          style: AppText.micro.muted,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.schedule_rounded, size: 12, color: AppColors.textMuted),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        food.pickupWindow,
                        style: AppText.micro.muted,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (mode == FoodListMode.donor) meta else Text(food.dietary, style: AppText.micro.forest),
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

/// `Cards.donationRow` — riwayat donasi / fidyah.
class DonationRow extends StatelessWidget {
  const DonationRow({super.key, required this.donation, required this.onTap, this.showDonor = false});

  final Donation donation;
  final VoidCallback onTap;
  final bool showDonor;

  @override
  Widget build(BuildContext context) {
    final isFidyah = donation.isFidyah;
    return ShCard(
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBox(
            icon: isFidyah ? Icons.calculate_outlined : Icons.card_giftcard_rounded,
            bg: isFidyah ? AppColors.orange100 : AppColors.sage100,
            fg: isFidyah ? AppColors.orange600 : AppColors.forest700,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        donation.foodName,
                        style: AppText.bodySm.w700,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    donationBadge(donation.status),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${showDonor ? donation.donorName : donation.umkmName} · ${donation.portions} porsi',
                  style: AppText.caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(child: Text(donation.createdAt, style: AppText.micro.muted)),
                    Text(formatRupiah(donation.totalAmount), style: AppText.bodySm.w800.forest.num),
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

/// `Cards.requestRow` — permintaan makanan (Penerima & UMKM).
class RequestRow extends StatelessWidget {
  const RequestRow({super.key, required this.request, required this.onTap, this.showBeneficiary = false});

  final FoodRequest request;
  final VoidCallback onTap;
  final bool showBeneficiary;

  @override
  Widget build(BuildContext context) {
    return ShCard(
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const IconBox(icon: Icons.restaurant_rounded, iconSize: 19),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        request.foodName,
                        style: AppText.bodySm.w700,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    requestBadge(request.status),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${showBeneficiary ? request.beneficiaryName : request.umkmName} · ${request.portions} porsi',
                  style: AppText.caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        request.pickupSlot,
                        style: AppText.micro.muted,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(request.pickupCode, style: AppText.micro.forest.num),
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

/// Pemberitahuan bahwa transaksi masih simulasi (belum ada payment gateway).
class SimulationNotice extends StatelessWidget {
  const SimulationNotice({super.key, this.message});
  final String? message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.infoBg,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, size: 18, color: AppColors.info),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message ??
                  'Pembayaran masih berupa simulasi — tidak ada dana yang ditarik. Integrasi payment gateway menyusul.',
              style: AppText.caption.copyWith(color: AppColors.info),
            ),
          ),
        ],
      ),
    );
  }
}
