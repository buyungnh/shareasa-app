import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/maps.dart';
import '../../../core/utils/geo.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/data/sync_service.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/not_found.dart';
import '../../../shared/widgets/social_share_sheet.dart';
import '../../map/pages/umkm_map_page.dart';
import '../../../shared/widgets/online_badge.dart';

/// DON-04 & PEN-06 — Profil Mitra UMKM (dipakai Donatur & Penerima).
class UmkmDetailPage extends ConsumerWidget {
  const UmkmDetailPage({super.key, required this.umkmId, required this.viewer});

  final String umkmId;
  final AppRole viewer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appStoreProvider);
    final umkm = data.umkmById(umkmId);
    if (umkm == null) {
      return const NotFoundScaffold(
        title: 'Profil UMKM',
        heading: 'UMKM Tidak Ditemukan',
        message: 'Data mitra UMKM tidak tersedia.',
        icon: Icons.storefront_outlined,
      );
    }
    final isBen = viewer == AppRole.beneficiary;
    final foods = data.products.where((p) => p.umkmId == umkm.id && p.isAvailable).toList();
    final reviews = data.reviewsForUmkm(umkm.id);

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: ShTopBar(
        title: 'Profil Mitra UMKM',
        dark: true,
        actions: [
          ShIconButton(
            icon: Icons.share_outlined,
            style: ShIconButtonStyle.glass,
            iconSize: 18,
            tooltip: 'Bagikan Profil UMKM',
            onTap: () => showSocialShareSheet(
              context,
              ref,
              title: umkm.name,
              description: '${umkm.category} di ${umkm.area} · ${umkm.totalDistributed} porsi tersalurkan melalui Shareasa.',
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          HeroForest(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: Row(
              children: [
                Container(
                  width: 62,
                  height: 62,
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0x47FFFFFF), width: 2),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: FoodImage(umkm.image, background: AppColors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(umkm.name, style: AppText.title.white),
                      Text(
                        umkm.owner.isNotEmpty ? 'Oleh ${umkm.owner} · ${umkm.category}' : umkm.category,
                        style: AppText.caption.copyWith(color: const Color(0xD1FFFFFF)),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          UmkmOnlineBadge(umkm: umkm),
                          StatusBadge('★ ${umkm.rating}', tone: BadgeTone.white),
                          if (shortAreaOf(umkm).isNotEmpty)
                            StatusBadge(shortAreaOf(umkm), icon: Icons.location_on_outlined, tone: BadgeTone.white),
                          if (umkm.halal && umkm.verified)
                            const StatusBadge('Halal & Terverifikasi', tone: BadgeTone.success)
                          else if (umkm.halal)
                            const StatusBadge('Halal', tone: BadgeTone.success),
                        ],
                      ),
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
                Row(
                  children: [
                    Expanded(child: KpiCard(label: 'Total Tersalurkan', value: '${umkm.totalDistributed} Porsi')),
                    const SizedBox(width: 10),
                    Expanded(
                      child: KpiCard(
                        label: 'Jarak Lokasi',
                        // Perlu lokasi pengguna & lokasi toko; bila belum ada, tampil "-".
                        value: formatDistanceOrNull(umkm.distanceKm) ?? '-',
                        valueColor: AppColors.orange600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                ShCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!umkm.image.endsWith('.svg') && umkm.image.isNotEmpty) ...[
                        FoodImage(umkm.image, width: double.infinity, height: 170, radius: AppRadius.md),
                        const SizedBox(height: 12),
                      ],
                      Text('Informasi UMKM', style: AppText.cardTitle),
                      const SizedBox(height: 8),
                      Text(umkm.description, style: AppText.bodySm.secondary),
                      const SizedBox(height: 12),
                      KvRow(label: 'Alamat', value: umkm.address),
                      KvRow(
                        label: 'Jam Operasional',
                        value: umkm.openHours.isEmpty ? '-' : umkm.openHours,
                        last: true,
                      ),
                      if (umkm.hasLocation) ...[
                        const SizedBox(height: 12),
                        UmkmMiniMap(
                          umkm: umkm,
                          userLocation: data.userLocation,
                          onExpand: () => context.push('/map?umkmId=${umkm.id}'),
                        ),
                      ],
                      const SizedBox(height: 12),
                      GoogleMapsButton(
                        uri: GoogleMaps.route(
                          destination: umkm.hasLocation
                              ? GoogleMaps.coords(umkm.lat!, umkm.lng!)
                              : '${umkm.name}, ${umkm.address}, ${umkm.area}',
                        ),
                        label: 'Rute ke Toko (Google Maps)',
                        small: true,
                      ),
                      if (viewer != AppRole.umkm && ref.watch(syncEnabledProvider)) ...[
                        const SizedBox(height: 10),
                        if (umkm.hasOwner)
                          _DirectUmkmChatButton(umkm: umkm, viewer: viewer)
                        else
                          Text(
                            'Toko katalog ini belum memiliki akun pengelola aktif untuk chat.',
                            style: AppText.micro.muted,
                          ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text('Menu Tersedia (${foods.length})', style: AppText.section),
                const SizedBox(height: 12),
                if (foods.isEmpty)
                  const StateBox(
                    icon: Icons.inventory_2_outlined,
                    title: 'Belum Ada Menu Aktif',
                    message: 'Mitra UMKM sedang memperbarui stok hari ini.',
                  )
                else
                  for (final food in foods) ...[
                    FoodListCard(
                      food: food,
                      umkm: umkm,
                      mode: isBen ? FoodListMode.beneficiary : FoodListMode.donor,
                      onTap: () => context.push(isBen ? '/beneficiary/food/${food.id}' : '/donor/food/${food.id}'),
                    ),
                    const SizedBox(height: 12),
                  ],
                if (reviews.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text('Ulasan Terverifikasi (${reviews.length})', style: AppText.section),
                  const SizedBox(height: 10),
                  for (final rev in reviews.take(4)) ...[
                    ShCard(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(child: Text(rev.authorName, style: AppText.bodySm.w700)),
                              StatusBadge('★ ${rev.rating}', tone: BadgeTone.orange),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(rev.comment, style: AppText.caption.withColor(AppColors.textPrimary)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DirectUmkmChatButton extends ConsumerStatefulWidget {
  const _DirectUmkmChatButton({required this.umkm, required this.viewer});
  final Umkm umkm;
  final AppRole viewer;

  @override
  ConsumerState<_DirectUmkmChatButton> createState() => _DirectUmkmChatButtonState();
}

class _DirectUmkmChatButtonState extends ConsumerState<_DirectUmkmChatButton> {
  bool _opening = false;

  Future<void> _open() async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      final thread = await ref.read(appStoreProvider.notifier).ensureDirectChat(
            umkmId: widget.umkm.id,
            viewer: widget.viewer,
          );
      if (!mounted) return;
      context.push('/chat/${thread.txId}?channel=${thread.channelType.dbValue}');
    } catch (e) {
      if (!mounted) return;
      showShToast(context, e.toString().replaceFirst('Exception: ', ''), ToastType.error);
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ShButton(
      label: 'Chat Mitra UMKM',
      icon: Icons.chat_bubble_outline_rounded,
      variant: ShButtonVariant.secondary,
      small: true,
      block: true,
      loading: _opening,
      onPressed: _open,
    );
  }
}
