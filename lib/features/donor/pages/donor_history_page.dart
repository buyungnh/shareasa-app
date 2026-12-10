import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/not_found.dart';
import '../../../shared/widgets/payment_proof_picker.dart';
import '../../../shared/widgets/return_request_sheet.dart';
import '../../../shared/widgets/status.dart';
import '../../directory/pages/directory_pages.dart';

/// DON-10 — Riwayat Donasi & Fidyah (tab Semua / Makanan / Fidyah).
class DonorHistoryPage extends ConsumerStatefulWidget {
  const DonorHistoryPage({super.key});

  @override
  ConsumerState<DonorHistoryPage> createState() => _DonorHistoryPageState();
}

class _DonorHistoryPageState extends ConsumerState<DonorHistoryPage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(appStoreProvider.select((s) => s.donations));
    final list = switch (_tab) {
      1 => all.where((d) => d.type == DonationType.food).toList(),
      2 => all.where((d) => d.type == DonationType.fidyah).toList(),
      _ => all,
    };
    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Riwayat Donasi & Fidyah', back: false),
      body: Column(
        children: [
          ShUnderlineTabs(
            labels: ['Semua (${all.length})', 'Makanan', 'Fidyah'],
            index: _tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
          Expanded(
            child: list.isEmpty
                ? SingleChildScrollView(
                    child: StateBox(
                      icon: Icons.schedule_rounded,
                      title: 'Belum Ada Riwayat',
                      message: 'Donasi makanan dan pembayaran Fidyah Anda akan tercatat di sini.',
                      actionLabel: 'Mulai Donasi',
                      onAction: () => context.go('/donor/discover'),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, i) => DonationRow(
                      donation: list[i],
                      onTap: () => context.push('/donor/history/${list[i].id}'),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// DON-11 — Detail Riwayat / Bukti Transaksi.
class DonorHistoryDetailPage extends ConsumerWidget {
  const DonorHistoryDetailPage({super.key, required this.donationId});
  final String donationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(appStoreProvider.select((s) => s.donationById(donationId)));
    if (d == null) {
      return const NotFoundScaffold(
        title: 'Detail Riwayat',
        heading: 'Riwayat Tidak Ditemukan',
        message: 'Data transaksi tidak tersedia.',
      );
    }
    final done = d.status == DonationStatus.completed;

    Widget softNote(String label, String text) => Padding(
          padding: const EdgeInsets.only(top: 12),
          child: ShCard(
            soft: true,
            padding: const EdgeInsets.all(12),
            child: SizedBox(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: AppText.micro.muted),
                  const SizedBox(height: 4),
                  Text(text, style: AppText.caption),
                ],
              ),
            ),
          ),
        );

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Bukti Transaksi'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          ShCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: StatusBadge(
                          d.isFidyah ? 'Fidyah' : 'Donasi Makanan',
                          tone: d.isFidyah ? BadgeTone.warning : BadgeTone.forest,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    donationBadge(d.status),
                  ],
                ),
                const SizedBox(height: 12),
                Text(d.foodName, style: AppText.title),
                const SizedBox(height: 4),
                Text(d.createdAt, style: AppText.caption),
                const Divider(height: 24),
                KvRow(label: 'ID Transaksi', value: d.id),
                KvRow(label: 'Mitra UMKM', value: d.umkmName),
                ?targetRecipientKv(context, d.targetRecipientId),
                if (d.deliveryAddress.isNotEmpty) KvRow(label: 'Alamat Penyaluran', value: d.deliveryAddress),
                KvRow(label: 'Jumlah Porsi', value: '${d.portions} Porsi'),
                KvRow(label: 'Kurir', value: d.courier),
                if (d.trackingNumber.isNotEmpty)
                  KvRow(label: 'Nomor Resi', value: d.trackingNumber, valueStyle: AppText.bodySm.w700.forest.num),
                if (d.shippingFee > 0) KvRow(label: 'Ongkir', value: formatRupiah(d.shippingFee)),
                if (d.serviceFee > 0) KvRow(label: 'Biaya Layanan', value: formatRupiah(d.serviceFee)),
                if (d.discountAmount > 0)
                  KvRow(label: 'Diskon (${d.voucherCode})', value: '-${formatRupiah(d.discountAmount)}'),
                if (d.fidyahDays > 0)
                  KvRow(label: 'Hari Fidyah', value: '${d.fidyahDays} Hari × ${d.fidyahPeople > 0 ? d.fidyahPeople : 1} Orang'),
                KvRow(label: 'Metode Bayar', value: d.paymentMethod),
                KvRow(label: 'Status Bayar', value: d.paymentConfirmationStatus.label),
                KvRow(
                  label: 'Total Pembayaran',
                  value: formatRupiah(d.totalAmount),
                  valueStyle: AppText.section.forest.num,
                  last: true,
                ),
                if (d.niat.isNotEmpty) softNote('Niat Fidyah', '"${d.niat}"'),
                if (d.note.isNotEmpty) softNote('Catatan', d.note),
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
          if (done) ...[
            ShButton(
              label: 'Lihat Bukti Penyerahan & E-Struk',
              icon: Icons.photo_camera_outlined,
              block: true,
              onPressed: () => context.push('/donor/donation/${d.id}/proof'),
            ),
            const SizedBox(height: 8),
          ],
          ShButton(
            label: 'Lihat Peta Live Location & Linimasa',
            icon: Icons.navigation_outlined,
            variant: done ? ShButtonVariant.secondary : ShButtonVariant.primary,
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
            label: d.isFidyah ? 'Tunaikan Fidyah Lagi' : 'Donasi Lagi',
            variant: ShButtonVariant.ghost,
            block: true,
            onPressed: () {
              if (d.isFidyah) {
                context.push('/donor/fidyah/calculator');
              } else {
                if (d.foodId != null) {
                  ref.read(appStoreProvider.notifier).startSponsorDraft(d.foodId!, portions: d.portions);
                }
                context.push('/donor/donate/new');
              }
            },
          ),
          const SizedBox(height: 8),
          ShButton(
            label: 'Ajukan Retur / Komplain',
            icon: Icons.assignment_return_outlined,
            variant: ShButtonVariant.ghost,
            block: true,
            onPressed: () => showReturnRequestSheet(context, orderCode: d.id),
          ),
        ],
      ),
    );
  }
}
