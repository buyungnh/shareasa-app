import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/widgets/payment_breakdown.dart';
import '../../../shared/widgets/payment_proof_picker.dart';

/// Rincian Pembelian setelah checkout: setiap pesanan (per toko) beserta harga makanan,
/// pajak, ongkir, biaya admin, PPN, diskon, dan total keseluruhan.
class PurchaseReceiptPage extends ConsumerWidget {
  const PurchaseReceiptPage({super.key, required this.orderIds});
  final List<String> orderIds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appStoreProvider);
    final orders = [for (final id in orderIds) ?data.donationById(id)];
    final all = OrderCharges.sum(orders.map(OrderCharges.of));

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: ShTopBar(title: 'Rincian Pembelian', onBack: () => context.go('/donor/history')),
      body: orders.isEmpty
          ? const Center(child: Text('Pesanan tidak ditemukan.'))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                ShCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(Icons.receipt_long_rounded, size: 34, color: AppColors.forest700),
                      const SizedBox(height: 8),
                      Text('Pesanan Dibuat', style: AppText.title, textAlign: TextAlign.center),
                      const SizedBox(height: 4),
                      Text(
                        '${orders.length} pesanan · ${orders.fold<int>(0, (s, d) => s + d.portions)} porsi',
                        style: AppText.caption,
                        textAlign: TextAlign.center,
                      ),
                      const Divider(height: 24),
                      Text('Total Keseluruhan', style: AppText.cardTitle),
                      const SizedBox(height: 8),
                      PaymentBreakdown(
                        charges: all,
                        foodLabel: 'Harga Makanan',
                        shippingLabel: 'Ongkir',
                        adminFeeLabel: 'Biaya Admin Shareasa (${orders.where((d) => d.serviceFee > 0).length} pesanan)',
                        voucherCode: orders.map((d) => d.voucherCode).firstWhere((c) => c.isNotEmpty, orElse: () => ''),
                        totalLabel: 'Total Tagihan',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                for (final d in orders) ...[
                  ShCard(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(d.foodName, style: AppText.label),
                        const SizedBox(height: 2),
                        Text('${d.umkmName} · ${d.id}', style: AppText.caption),
                        if (d.trackingNumber.isNotEmpty)
                          Text('Resi ${d.trackingNumber} · ${d.courier}', style: AppText.caption),
                        const SizedBox(height: 8),
                        PaymentBreakdown(
                          charges: OrderCharges.of(d),
                          foodLabel: 'Harga Makanan (${d.portions} × ${formatRupiah(d.unitPrice)})',
                          shippingLabel: 'Ongkir (${d.courier})',
                          voucherCode: d.voucherCode,
                          totalLabel: 'Subtotal Pesanan',
                          showNote: false,
                        ),
                        const SizedBox(height: 8),
                        PaymentProofStatusBanner(
                          donation: d,
                          onUpload: () => showUploadPaymentProofSheet(context, ref, d),
                          onPreview: () => showPaymentProofPreview(context, d),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: () => context.push('/donor/donation/${d.id}/status'),
                            child: const Text('Lihat Status & Lacak'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                const SizedBox(height: 6),
                ShButton(
                  label: 'Ke Riwayat Donasi',
                  variant: ShButtonVariant.secondary,
                  block: true,
                  onPressed: () => context.go('/donor/history'),
                ),
              ],
            ),
    );
  }
}
