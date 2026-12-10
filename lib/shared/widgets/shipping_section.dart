import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/location_service.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/geo.dart';
import '../../core/widgets/widgets.dart';
import '../models/models.dart';
import '../state/app_store.dart';

/// Pilihan kurir (GoSend / Diantar Vendor) + rincian ongkir per toko, dihitung dari
/// jarak toko → tujuan dan berat paket ([ShippingTariff]).
class ShippingSection extends ConsumerStatefulWidget {
  const ShippingSection({
    super.key,
    required this.items,
    required this.courierId,
    required this.targetRecipientId,
    required this.onCourierChanged,
  });

  final List<CartItem> items;
  final String courierId;
  final String targetRecipientId;
  final ValueChanged<String> onCourierChanged;

  @override
  ConsumerState<ShippingSection> createState() => _ShippingSectionState();
}

class _ShippingSectionState extends ConsumerState<ShippingSection> {
  bool _locating = false;

  Future<void> _useMyLocation() async {
    setState(() => _locating = true);
    try {
      final loc = await ref.read(locationServiceProvider).current();
      ref.read(appStoreProvider.notifier).setUserLocation(loc.lat, loc.lng);
    } on LocationFailure catch (e) {
      if (mounted) showShToast(context, e.message, ToastType.error);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appStoreProvider);
    final dest = data.deliveryPointFor(widget.targetRecipientId);
    List<ShipmentGroup> groupsFor(String id) =>
        data.shipmentsFor(widget.items, courierId: id, targetRecipientId: widget.targetRecipientId);
    final selected = groupsFor(widget.courierId);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Pengiriman & Ongkos Kirim', style: AppText.section),
        const SizedBox(height: 4),
        Text(
          dest == null
              ? 'Ongkir dihitung dari jarak toko ke tujuan dan berat paket.'
              : 'Tujuan: ${dest.label} · ongkir dihitung dari jarak & berat paket.',
          style: AppText.caption,
        ),
        if (dest == null) ...[
          const SizedBox(height: 8),
          ShCard(
            soft: true,
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                const Icon(Icons.near_me_outlined, size: 18, color: AppColors.forest700),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Pilih lembaga tujuan di atas, atau pakai lokasimu sebagai titik antar.',
                    style: AppText.caption,
                  ),
                ),
                const SizedBox(width: 8),
                ShButton(
                  label: 'Lokasi Saya',
                  small: true,
                  variant: ShButtonVariant.secondary,
                  loading: _locating,
                  onPressed: _useMyLocation,
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        for (final c in CourierOption.options) ...[
          () {
            final groups = groupsFor(c.id);
            final ready = groups.isNotEmpty && groups.every((g) => g.ready);
            final fee = groups.fold<int>(0, (s, g) => s + g.shippingFee + g.serviceFee);
            final outOfRange = groups.any((g) => g.quote?.outOfRange ?? false);
            return OptionCard(
              selected: widget.courierId == c.id,
              leading: IconBox(
                icon: c.id == 'vendor' ? Icons.storefront_rounded : Icons.two_wheeler_rounded,
                size: 34,
                iconSize: 17,
              ),
              title: c.tariff.name,
              subtitle: '${c.tariff.description} · ${c.eta}',
              trailing: Text(
                ready ? formatRupiah(fee) : (outOfRange ? 'Terlalu jauh' : '—'),
                style: ready ? AppText.bodySm.w800.forest.num : AppText.caption.copyWith(color: AppColors.error),
              ),
              onTap: () => widget.onCourierChanged(c.id),
            );
          }(),
          const SizedBox(height: 8),
        ],
        for (final g in selected) ...[
          const SizedBox(height: 2),
          _ShipmentDetail(group: g, showStoreName: selected.length > 1),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _ShipmentDetail extends StatelessWidget {
  const _ShipmentDetail({required this.group, required this.showStoreName});

  final ShipmentGroup group;
  final bool showStoreName;

  @override
  Widget build(BuildContext context) {
    final q = group.quote;
    return ShCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showStoreName) ...[
            Text(group.umkmName, style: AppText.bodySm.w700),
            const SizedBox(height: 4),
          ],
          if (q != null) ...[
            KvRow(label: 'Jarak (garis lurus)', value: formatDistance(q.distanceKm)),
            KvRow(label: 'Berat paket', value: q.weightLabel),
            KvRow(
              label: 'Tarif dasar (≤ ${q.tariff.baseKm.toStringAsFixed(0)} km)',
              value: formatRupiah(q.tariff.baseFee),
            ),
            if (q.extraKm > 0)
              KvRow(
                label: '+${q.extraKm} km × ${formatRupiah(q.tariff.perKm)}',
                value: formatRupiah(q.distanceFee),
              ),
            if (q.extraKg > 0)
              KvRow(
                label: '+${q.extraKg} kg × ${formatRupiah(q.tariff.perKg)} (lebih dari ${q.tariff.freeKg.toStringAsFixed(0)} kg)',
                value: formatRupiah(q.weightFee),
              ),
            KvRow(label: 'Biaya layanan Shareasa', value: formatRupiah(q.serviceFee)),
            KvRow(
              label: 'Ongkir + layanan',
              value: formatRupiah(q.total),
              valueStyle: AppText.bodySm.w800.forest.num,
              last: group.problem == null,
            ),
          ],
          if (group.problem != null) ...[
            if (q != null) const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline_rounded, size: 16, color: AppColors.error),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(group.problem!, style: AppText.caption.copyWith(color: AppColors.error)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
