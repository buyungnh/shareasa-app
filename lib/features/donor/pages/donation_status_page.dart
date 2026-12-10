import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/not_found.dart';
import '../../../shared/widgets/payment_proof_picker.dart';
import '../../../shared/widgets/status.dart';
import '../../directory/pages/directory_pages.dart';

/// DON-08 — Status Donasi.
class DonationStatusPage extends ConsumerWidget {
  const DonationStatusPage({super.key, required this.donationId});
  final String donationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(appStoreProvider.select((s) => s.donationById(donationId)));
    if (d == null) {
      return const NotFoundScaffold(
        title: 'Status Donasi',
        heading: 'Transaksi Tidak Ditemukan',
        message: 'ID donasi tidak ditemukan.',
        actionLabel: 'Ke Riwayat',
        actionRoute: '/donor/history',
      );
    }
    final done = d.status == DonationStatus.completed;

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Status Donasi'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          ShCard(
            child: Column(
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: done ? AppColors.successBg : AppColors.sage100,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Icon(
                    done ? Icons.check_circle_outline_rounded : Icons.local_shipping_outlined,
                    size: 32,
                    color: done ? AppColors.success : AppColors.forest700,
                  ),
                ),
                const SizedBox(height: 12),
                donationBadge(d.status),
                const SizedBox(height: 8),
                Text(d.foodName, style: AppText.title, textAlign: TextAlign.center),
                const SizedBox(height: 4),
                Text.rich(
                  TextSpan(
                    text: 'No. Transaksi: ',
                    style: AppText.caption,
                    children: [TextSpan(text: d.id, style: AppText.caption.w700.withColor(AppColors.textPrimary))],
                  ),
                ),
              ],
            ),
          ),
          if (d.isSimulated && !d.hasPaymentProof) ...[const SizedBox(height: 16), const SimulationNotice()],
          const SizedBox(height: 16),
          PaymentProofStatusBanner(
            donation: d,
            onUpload: () => showUploadPaymentProofSheet(context, ref, d),
            onPreview: () => showPaymentProofPreview(context, d),
          ),
          const SizedBox(height: 16),
          ShCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Ringkasan Penyaluran', style: AppText.cardTitle),
                const SizedBox(height: 8),
                KvRow(label: 'Mitra UMKM', value: d.umkmName),
                ?targetRecipientKv(context, d.targetRecipientId),
                if (d.deliveryAddress.isNotEmpty) KvRow(label: 'Alamat Penyaluran', value: d.deliveryAddress),
                KvRow(label: 'Jumlah Porsi', value: '${d.portions} Porsi'),
                KvRow(label: 'Kurir', value: d.courier),
                if (d.trackingNumber.isNotEmpty)
                  KvRow(label: 'No. Resi', value: d.trackingNumber, valueStyle: AppText.bodySm.w700.forest.num),
                if (d.shippingFee > 0) KvRow(label: 'Ongkos Kirim', value: formatRupiah(d.shippingFee)),
                if (d.serviceFee > 0) KvRow(label: 'Biaya Layanan Shareasa', value: formatRupiah(d.serviceFee)),
                if (d.discountAmount > 0)
                  KvRow(
                    label: 'Diskon (${d.voucherCode})',
                    value: '-${formatRupiah(d.discountAmount)}',
                    valueStyle: AppText.bodySm.w700.success.num,
                  ),
                KvRow(
                  label: 'Total Donasi',
                  value: formatRupiah(d.totalAmount),
                  valueStyle: AppText.bodySm.w700.forest.num,
                ),
                KvRow(label: 'Metode Pembayaran', value: d.paymentMethod),
                KvRow(label: 'Status Pembayaran', value: d.paymentConfirmationStatus.label),
                if (d.gatewayRef.isNotEmpty) KvRow(label: 'Ref. Pembayaran', value: d.gatewayRef),
                KvRow(label: 'Jadwal', value: d.scheduledDate, last: true),
                if (d.trackingNumber.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  ShButton(
                    label: 'Salin Nomor Resi (${d.trackingNumber})',
                    icon: Icons.copy_rounded,
                    variant: ShButtonVariant.secondary,
                    small: true,
                    block: true,
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: d.trackingNumber));
                      showShToast(context, 'Nomor resi disalin!', ToastType.success);
                    },
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (done)
            ShButton(
              label: 'Lihat Bukti Selesai & Struk',
              icon: Icons.check_circle_outline_rounded,
              block: true,
              onPressed: () => context.push('/donor/donation/${d.id}/proof'),
            )
          else
            ShButton(
              label: 'Lacak Live Location',
              icon: Icons.navigation_outlined,
              trailingIcon: Icons.arrow_forward_rounded,
              block: true,
              onPressed: () => context.push('/donor/donation/${d.id}/track'),
            ),
          const SizedBox(height: 8),
          ShButton(
            label: 'Chat Mitra UMKM',
            icon: Icons.chat_bubble_outline_rounded,
            variant: ShButtonVariant.outline,
            block: true,
            onPressed: () => context.push('/chat/${d.id}?channel=donor_umkm'),
          ),
          if (d.hasBeneficiary) ...[
            const SizedBox(height: 8),
            ShButton(
              label: 'Chat Penerima (${d.beneficiaryName})',
              icon: Icons.chat_bubble_outline_rounded,
              variant: ShButtonVariant.outline,
              block: true,
              onPressed: () => context.push('/chat/${d.id}?channel=donor_beneficiary'),
            ),
          ],
          const SizedBox(height: 8),
          ShButton(
            label: 'Lihat Semua Riwayat Donasi',
            variant: ShButtonVariant.secondary,
            block: true,
            onPressed: () => context.go('/donor/history'),
          ),
        ],
      ),
    );
  }
}
