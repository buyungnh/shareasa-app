import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/utils/geo.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/widgets/not_found.dart';

/// DON-03 — Detail Paket Donasi.
class DonorFoodDetailPage extends ConsumerWidget {
  const DonorFoodDetailPage({super.key, required this.foodId});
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
        actionLabel: 'Kembali',
        actionRoute: '/donor/discover',
      );
    }
    final umkm = data.umkmById(food.umkmId);

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Detail Paket Donasi'),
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
                      StatusBadge(food.dietary, tone: BadgeTone.success),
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
                    text: formatRupiah(food.pricePerPortion),
                    style: AppText.section.forest.num,
                    children: [TextSpan(text: ' / porsi', style: AppText.caption)],
                  ),
                ),
                const SizedBox(height: 16),
                ShCard(
                  soft: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text('Progres Target Harian', style: AppText.caption.w700.withColor(AppColors.textPrimary))),
                          Text(
                            '${food.fundedPortions} / ${food.targetPortions} Porsi (${food.fundingPercent}%)',
                            style: AppText.caption.w800.forest.num,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ShProgressBar(value: food.fundingProgress),
                      const SizedBox(height: 8),
                      Text('Stok siap salur saat ini: ${food.stockAvailable} porsi.', style: AppText.micro.muted),
                    ],
                  ),
                ),
                if (umkm != null) ...[
                  const SizedBox(height: 16),
                  ShCard(
                    padding: const EdgeInsets.all(12),
                    onTap: () => context.push('/donor/umkm/${umkm.id}'),
                    child: Row(
                      children: [
                        FoodImage(umkm.image, width: 46, height: 46, radius: AppRadius.md),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(child: Text(umkm.name, style: AppText.cardTitle, overflow: TextOverflow.ellipsis)),
                                  const SizedBox(width: 8),
                                  const StatusBadge('Mitra'),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text([umkm.area, ?formatDistanceOrNull(umkm.distanceKm), '★ ${umkm.rating}'].join(' · '), style: AppText.caption),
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
                      Text('Deskripsi & Kelayakan', style: AppText.cardTitle),
                      const SizedBox(height: 8),
                      Text(food.description, style: AppText.bodySm.secondary),
                      const Divider(height: 24),
                      KvRow(label: 'Waktu Masak', value: food.cookingTime),
                      KvRow(label: 'Layak Konsumsi Hingga', value: food.expiryTime),
                      KvRow(label: 'Jadwal Penyaluran', value: food.pickupWindow, last: true),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: StickyFooter(
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Mulai dari', style: AppText.caption),
                  Text('${formatRupiah(food.pricePerPortion)}/porsi', style: AppText.cardTitle.forest.num),
                ],
              ),
            ),
            ShButton(
              label: 'Donasikan Paket Ini',
              onPressed: food.isAvailable
                  ? () {
                      ref.read(appStoreProvider.notifier).startSponsorDraft(food.id);
                      context.push('/donor/donate/new');
                    }
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
