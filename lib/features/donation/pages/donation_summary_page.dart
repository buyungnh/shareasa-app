import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/utils/geo.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/data/surabaya_directory.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/widgets/payment_breakdown.dart';
import '../../../shared/widgets/cards.dart';

/// DON-06 — Ringkasan Donasi.
class DonationSummaryPage extends ConsumerWidget {
  const DonationSummaryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appStoreProvider);
    final d = data.donationDraft;
    final isDirect = d.mode == DonationMode.directFood;
    final food = data.foodById(d.foodId);
    final umkm = food == null ? null : data.umkmById(food.umkmId);
    final courier = CourierOption.byId(d.courierId);
    final subtotal = isDirect ? 0 : (food?.pricePerPortion ?? 0) * d.portions;
    final voucher = d.voucherCode.isEmpty ? null : data.voucherByCode(d.voucherCode);
    final discount = isDirect ? 0 : (voucher?.calculateDiscount(subtotal, d.shippingFee) ?? d.discountAmount);
    final charges = data.chargesFor(food: subtotal, shipping: d.shippingFee, adminFee: d.serviceFee, discount: discount);

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Ringkasan Donasi'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          ShCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StatusBadge(isDirect ? 'Donasi Makanan Langsung' : 'Sponsor Paket UMKM'),
                const SizedBox(height: 8),
                Text(isDirect ? d.customFoodName : (food?.name ?? '-'), style: AppText.title),
                const SizedBox(height: 4),
                Text(
                  isDirect ? d.customPickupAddress : (umkm == null ? '' : '${umkm.name} · ${umkm.area}'),
                  style: AppText.caption,
                ),
                const Divider(height: 24),
                KvRow(label: 'Jumlah Porsi', value: '${d.portions} Porsi'),
                KvRow(label: 'Jadwal Penyaluran', value: d.scheduledDate, last: isDirect ? false : false),
                if (SurabayaDirectory.recipientById(d.targetRecipientId) case final target?)
                  KvRow(label: 'Lembaga Tujuan', value: target.name),
                if (isDirect) ...[
                  KvRow(label: 'Kategori', value: d.customDietary),
                  KvRow(label: 'Masak / Kedaluwarsa', value: '${d.customCookingTime} – ${d.customExpiryTime}', last: true),
                ] else ...[
                  KvRow(label: 'Harga per Porsi', value: formatRupiah(food?.pricePerPortion ?? 0)),
                  if (d.deliveryAddress.isNotEmpty)
                    KvRow(label: 'Alamat Penyaluran', value: d.deliveryAddress),
                  const KvRow(label: 'Metode Pembayaran', value: 'QRIS'),
                  const Divider(height: 20),
                  Text('Rincian Pembayaran', style: AppText.cardTitle),
                  const SizedBox(height: 8),
                  PaymentBreakdown(
                    charges: charges,
                    foodLabel: 'Harga Makanan (${d.portions} porsi)',
                    shippingLabel:
                        'Ongkir (${courier.tariff.name}${d.distanceKm == null ? '' : ' · ${formatDistance(d.distanceKm!)}'})',
                    voucherCode: d.voucherCode,
                    totalLabel: 'Total Donasi',
                  ),
                ],
                if (d.note.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  ShCard(
                    soft: true,
                    padding: const EdgeInsets.all(12),
                    child: SizedBox(
                      width: double.infinity,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Catatan', style: AppText.micro.muted),
                          const SizedBox(height: 4),
                          Text(d.note, style: AppText.caption),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          SimulationNotice(
            message: isDirect
                ? 'Donasi langsung akan dicatat dan dijadwalkan penjemputannya oleh relawan Shareasa.'
                : 'Pembayaran dilakukan via QRIS resmi Shareasa. Setelah transfer, unggah screenshot bukti bayar untuk diverifikasi Admin.',
          ),
        ],
      ),
      bottomNavigationBar: StickyFooter(
        child: ShButton(
          label: 'Lanjut Konfirmasi Donasi',
          block: true,
          onPressed: () => context.push('/donor/donate/confirm'),
        ),
      ),
    );
  }
}
