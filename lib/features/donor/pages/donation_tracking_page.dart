import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/utils/maps.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/data/surabaya_directory.dart';
import '../../../shared/data/sync_service.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/widgets/not_found.dart';
import '../../../shared/widgets/status.dart';
import '../widgets/delivery_proof.dart';
import '../widgets/live_map.dart';

/// Rute Google Maps: asal = alamat UMKM penyalur, tujuan = koordinat lembaga tujuan
/// (Direktori Surabaya). Tanpa lembaga tujuan → menuju alamat UMKM dari lokasi pengguna.
Uri _routeUri(AppData data, Donation d) {
  final umkm = data.umkmById(d.umkmId);
  final umkmAddress = umkm == null ? d.umkmName : '${umkm.name}, ${umkm.address}, ${umkm.area}';
  final target = SurabayaDirectory.recipientById(d.targetRecipientId);
  if (target != null) {
    return GoogleMaps.route(origin: umkmAddress, destination: GoogleMaps.coords(target.lat, target.lng));
  }
  return GoogleMaps.route(destination: umkmAddress);
}

/// DON-09 — Live Tracking Donasi (peta simulasi + linimasa).
class DonationTrackingPage extends ConsumerWidget {
  const DonationTrackingPage({super.key, required this.donationId});
  final String donationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(appStoreProvider.select((s) => s.donationById(donationId)));
    if (d == null) {
      return const NotFoundScaffold(
        title: 'Lacak Donasi',
        heading: 'Data Tidak Ditemukan',
        message: 'Donasi tidak ditemukan.',
        actionLabel: 'Kembali',
        actionRoute: '/donor/history',
      );
    }
    final done = d.status == DonationStatus.completed;
    final live = d.liveTracking;
    final step = done ? 4 : (live?.progressStep ?? 2).clamp(0, 4);
    void openReceipt() => context.push('/donor/donation/${d.id}/proof');
    final entries = timelineEntries(d.timeline);
    // Tautan bukti pengiriman di langkah selesai terakhir (seperti halaman lacak kurir).
    final lastDone = entries.lastIndexWhere((e) => e.state == TimelineState.done);
    if (done && lastDone >= 0) {
      final e = entries[lastDone];
      entries[lastDone] = TimelineEntry(
        title: e.title,
        description: e.description,
        time: e.time,
        state: e.state,
        action: DeliveryProofLink(donation: d, onOpenReceipt: openReceipt),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: ShTopBar(
        title: 'Live Tracking Donasi',
        actions: [
          ShIconButton(
            icon: Icons.chat_bubble_outline_rounded,
            style: ShIconButtonStyle.soft,
            iconSize: 18,
            tooltip: 'Chat UMKM',
            onTap: () => context.push('/chat/${d.id}'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          Container(
            decoration: BoxDecoration(
              color: AppColors.white,
              border: Border.all(color: AppColors.border),
              borderRadius: BorderRadius.circular(AppRadius.lg),
              boxShadow: AppShadows.sm,
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 215,
                  child: Stack(
                    children: [
                      Positioned.fill(child: LiveMapCanvas(step: step)),
                      Positioned(
                        top: 10,
                        left: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: const Color(0xE6163B2C),
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              LiveDot(active: !done),
                              const SizedBox(width: 6),
                              Text(done ? 'Tiba di Lokasi' : 'LIVE (SIMULASI)', style: AppText.micro.w700.white),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        top: 10,
                        right: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: const Color(0xF0FFFFFF),
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                            boxShadow: AppShadows.xs,
                          ),
                          child: Text(live?.eta ?? '-', style: AppText.micro.w800.forest),
                        ),
                      ),
                      if (done)
                        Positioned(
                          right: 10,
                          bottom: 10,
                          child: DeliveryProofMapChip(donation: d, onOpenReceipt: openReceipt),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'LOKASI TERKINI (${live?.lastUpdated ?? 'Baru saja'})',
                                  style: AppText.micro.muted,
                                ),
                                const SizedBox(height: 4),
                                Text(live?.currentLocation ?? '-', style: AppText.bodySm.w700),
                                const SizedBox(height: 4),
                                Text(
                                  'GPS: ${live?.coords ?? '-'} · ${live?.courierName ?? '-'}',
                                  style: AppText.micro.forest.num,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          donationBadge(d.status),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: ShButton(
                              label: 'Chat Mitra UMKM',
                              icon: Icons.chat_bubble_outline_rounded,
                              variant: ShButtonVariant.secondary,
                              small: true,
                              block: true,
                              onPressed: () => context.push('/chat/${d.id}'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: done
                                ? ShButton(
                                    label: 'Bukti Selesai',
                                    icon: Icons.check_circle_outline_rounded,
                                    small: true,
                                    block: true,
                                    onPressed: openReceipt,
                                  )
                                : ref.watch(syncEnabledProvider)
                                // Akun asli: status diperbarui oleh UMKM, bukan disimulasikan donatur.
                                ? ShButton(
                                    label: 'Muat Ulang',
                                    icon: Icons.refresh_rounded,
                                    variant: ShButtonVariant.accent,
                                    small: true,
                                    block: true,
                                    onPressed: () => ref.read(syncServiceProvider).refresh(),
                                  )
                                : ShButton(
                                    label: 'Update Lokasi',
                                    icon: Icons.navigation_outlined,
                                    variant: ShButtonVariant.accent,
                                    small: true,
                                    block: true,
                                    onPressed: () {
                                      ref.read(appStoreProvider.notifier).advanceDonationStep(d.id);
                                      showShToast(
                                        context,
                                        'Lokasi live & status penyaluran diperbarui (simulasi).',
                                        ToastType.success,
                                      );
                                    },
                                  ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (d.hasBeneficiary) ...[
                        ShButton(
                          label: 'Chat Penerima (${d.beneficiaryName})',
                          icon: Icons.chat_bubble_outline_rounded,
                          variant: ShButtonVariant.outline,
                          small: true,
                          block: true,
                          onPressed: () => context.push('/chat/${d.id}?channel=donor_beneficiary'),
                        ),
                        const SizedBox(height: 8),
                      ],
                      // Rute sungguhan di Google Maps (tanpa API key): dari UMKM ke lembaga tujuan.
                      GoogleMapsButton(uri: _routeUri(ref.read(appStoreProvider), d), small: true, label: 'Lihat Rute di Google Maps'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (done) ...[
            const SizedBox(height: 16),
            DeliveryProofCard(donation: d, onOpenReceipt: openReceipt),
          ],
          const SizedBox(height: 16),
          ShCard(
            soft: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${d.id} · ${d.portions} Porsi', style: AppText.micro.muted),
                          Text(d.foodName, style: AppText.bodySm.w700),
                        ],
                      ),
                    ),
                    Text(formatRupiah(d.totalAmount), style: AppText.bodySm.w700.forest.num),
                  ],
                ),
                const Divider(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Kurir: ${d.courier}${d.trackingNumber.isNotEmpty ? ' · Resi ${d.trackingNumber}' : ''}',
                        style: AppText.micro.forest,
                      ),
                    ),
                    if (d.trackingNumber.isNotEmpty)
                      ShTextLink(
                        'Salin Resi',
                        style: AppText.micro,
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: d.trackingNumber));
                          showShToast(context, 'Nomor resi disalin.', ToastType.success);
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          ShCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Linimasa Penyaluran', style: AppText.cardTitle),
                const SizedBox(height: 16),
                ShTimeline(entries: entries),
              ],
            ),
          ),
          if (done) ...[
            const SizedBox(height: 16),
            Material(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              clipBehavior: Clip.antiAlias,
              child: Ink(
                decoration: const BoxDecoration(gradient: AppColors.proofGradient),
                child: InkWell(
                  onTap: openReceipt,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        const IconBox(
                          icon: Icons.photo_camera_outlined,
                          bg: Color(0x33FFFFFF),
                          fg: AppColors.white,
                          size: 44,
                          iconSize: 22,
                          radius: 14,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Bukti Penyerahan Tersedia!', style: AppText.cardTitle.white),
                              Text(
                                'Lihat foto dokumentasi, struk digital & beri ulasan UMKM.',
                                style: AppText.caption.copyWith(color: const Color(0xE0FFFFFF)),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded, color: AppColors.white),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
