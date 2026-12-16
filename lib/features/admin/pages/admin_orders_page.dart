import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/payment_proof_picker.dart';
import '../../../shared/widgets/status.dart';

/// ADMIN-03 — Manajemen Pesanan, Logistik (Kurir & Resi), Permintaan & Retur.
class AdminOrdersPage extends ConsumerStatefulWidget {
  const AdminOrdersPage({super.key});

  @override
  ConsumerState<AdminOrdersPage> createState() => _AdminOrdersPageState();
}

class _AdminOrdersPageState extends ConsumerState<AdminOrdersPage> {
  int _tab = 0;
  String _statusFilter = 'Semua';

  void _openOrderLogistics(BuildContext context, Donation d) {
    showShSheet<void>(
      context,
      title: 'Kelola Logistik ${d.id}',
      builder: (ctx) => _OrderLogisticsForm(donation: d),
    );
  }

  void _openReturnReview(BuildContext context, ReturnRequest r) {
    showShSheet<void>(
      context,
      title: 'Proses Retur ${r.code}',
      builder: (ctx) => _ReturnReviewForm(request: r),
    );
  }

  Future<void> _rejectPayment(BuildContext context, Donation d) async {
    final reasonCtrl = TextEditingController(
      text: 'Bukti pembayaran tidak jelas atau nominal tidak sesuai.',
    );
    final reason = await showShModal<String>(
      context,
      title: 'Tolak Bukti Pembayaran ${d.id}',
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Jelaskan alasan penolakan agar donatur dapat mengunggah ulang bukti yang valid.',
            style: AppText.caption,
          ),
          const SizedBox(height: 12),
          ShTextField(
            label: 'Alasan Penolakan',
            controller: reasonCtrl,
            maxLines: 3,
            minLines: 2,
          ),
        ],
      ),
      actionsBuilder: (ctx) => [
        ShButton(
          label: 'Batal',
          variant: ShButtonVariant.secondary,
          onPressed: () => Navigator.of(ctx).pop(),
        ),
        ShButton(
          label: 'Tolak Bukti',
          variant: ShButtonVariant.danger,
          onPressed: () => Navigator.of(ctx).pop(reasonCtrl.text.trim()),
        ),
      ],
    );
    reasonCtrl.dispose();
    if (reason == null || !mounted) return;
    ref.read(appStoreProvider.notifier).adminConfirmPayment(d.id, approved: false, reason: reason);
    if (context.mounted) {
      showShToast(context, 'Bukti pembayaran ${d.id} ditolak & donatur diberitahu.', ToastType.warning);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appStoreProvider);
    final orders = _statusFilter == 'Semua'
        ? data.donations
        : data.donations.where((d) => d.status.name == _statusFilter).toList();
    final paymentQueue = [
      for (final d in data.donations)
        if (!d.isDirect &&
            (d.hasPaymentProof ||
                d.paymentConfirmationStatus == PaymentConfirmationStatus.awaitingConfirmation ||
                d.paymentConfirmationStatus == PaymentConfirmationStatus.rejected ||
                d.paymentConfirmationStatus == PaymentConfirmationStatus.confirmed))
          d,
    ]..sort((a, b) {
        int rank(PaymentConfirmationStatus s) => switch (s) {
              PaymentConfirmationStatus.awaitingConfirmation => 0,
              PaymentConfirmationStatus.rejected => 1,
              PaymentConfirmationStatus.awaitingUpload => 2,
              PaymentConfirmationStatus.simulated => 3,
              PaymentConfirmationStatus.confirmed => 4,
              PaymentConfirmationStatus.notRequired => 5,
            };
        return rank(a.paymentConfirmationStatus).compareTo(rank(b.paymentConfirmationStatus));
      });
    final pendingPayCount = paymentQueue.where((d) => d.needsAdminPaymentAcc).length;
    final requests = data.requests;
    final returns = data.returnRequests;

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Pesanan, Pembayaran & Retur', back: false, dark: true),
      body: Column(
        children: [
          ShUnderlineTabs(
            labels: [
              'Konfirmasi Bayar ($pendingPayCount)',
              'Pesanan (${data.donations.length})',
              'Permintaan (${requests.length})',
              'Retur (${returns.length})',
            ],
            index: _tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
          Expanded(
            child: switch (_tab) {
              0 => paymentQueue.isEmpty
                  ? const SingleChildScrollView(
                      child: StateBox(
                        icon: Icons.verified_outlined,
                        title: 'Belum Ada Bukti Pembayaran',
                        message: 'Bukti pembayaran QRIS yang diunggah donatur akan masuk di sini untuk dikonfirmasi.',
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                      itemCount: paymentQueue.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (ctx, i) {
                        final d = paymentQueue[i];
                        final payStatus = d.paymentConfirmationStatus;
                        final canAdminDecide = d.needsAdminPaymentAcc;
                        BadgeTone partyTone(PaymentPartyApproval p) => switch (p) {
                              PaymentPartyApproval.approved => BadgeTone.success,
                              PaymentPartyApproval.rejected => BadgeTone.error,
                              PaymentPartyApproval.pending => BadgeTone.warning,
                            };
                        return ShCard(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${d.id} · ${d.donorName}',
                                      style: AppText.caption.w700.forest.num,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  // Lencana mengecil di layar sempit agar tidak meluber.
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerRight,
                                      child: StatusBadge(
                                        payStatus.label,
                                        icon: paymentBadgeIcon(payStatus),
                                        tone: paymentBadgeTone(payStatus),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (d.hasPaymentProof) ...[
                                    InkWell(
                                      borderRadius: BorderRadius.circular(10),
                                      onTap: () => showPaymentProofPreview(context, d),
                                      child: FoodImage(d.paymentProofUrl, width: 72, height: 72, radius: 10),
                                    ),
                                    const SizedBox(width: 12),
                                  ],
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('${d.foodName} (${d.portions} porsi)', style: AppText.bodySm.w700),
                                        Text(
                                          '${d.umkmName} · ${d.paymentMethod}',
                                          style: AppText.caption,
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          formatRupiah(d.totalAmount),
                                          style: AppText.section.forest.num,
                                        ),
                                        if (d.paymentNote.isNotEmpty) ...[
                                          const SizedBox(height: 2),
                                          Text('Catatan: ${d.paymentNote}', style: AppText.micro),
                                        ],
                                        if (d.paymentUploadedAt.isNotEmpty)
                                          Text('Diunggah: ${d.paymentUploadedAt}', style: AppText.micro.muted),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              if (d.paymentRejectionReason.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  'Alasan ditolak: ${d.paymentRejectionReason}',
                                  style: AppText.micro.withColor(AppColors.error),
                                ),
                              ],
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  StatusBadge(
                                    'Admin: ${d.adminPaymentApproval.label}',
                                    tone: partyTone(d.adminPaymentApproval),
                                  ),
                                  StatusBadge(
                                    'UMKM: ${d.umkmPaymentApproval.label}',
                                    tone: partyTone(d.umkmPaymentApproval),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  if (d.hasPaymentProof)
                                    ShButton(
                                      label: 'Lihat Bukti',
                                      icon: Icons.zoom_in_rounded,
                                      variant: ShButtonVariant.outline,
                                      small: true,
                                      onPressed: () => showPaymentProofPreview(context, d),
                                    ),
                                  if (canAdminDecide) ...[
                                    ShButton(
                                      label: 'ACC Pembayaran',
                                      icon: Icons.check_circle_outline_rounded,
                                      small: true,
                                      onPressed: () {
                                        final umkmOk = d.umkmPaymentApproval == PaymentPartyApproval.approved;
                                        ref.read(appStoreProvider.notifier).adminConfirmPayment(d.id, approved: true);
                                        showShToast(
                                          context,
                                          umkmOk
                                              ? 'Pembayaran ${d.id} Lunas! Disetujui Admin & UMKM, saldo masuk dompet UMKM.'
                                              : 'ACC Admin tersimpan untuk ${d.id} · Menunggu ACC Pemilik UMKM.',
                                          ToastType.success,
                                        );
                                      },
                                    ),
                                    ShButton(
                                      label: 'Tolak Bukti',
                                      icon: Icons.cancel_outlined,
                                      variant: ShButtonVariant.danger,
                                      small: true,
                                      onPressed: () => _rejectPayment(context, d),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
              1 => ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                  children: [
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final s in ['Semua', ...DonationStatus.values.map((e) => e.name)]) ...[
                            ShChip(
                              label: s == 'Semua' ? 'Semua' : s.toUpperCase(),
                              active: _statusFilter == s,
                              onTap: () => setState(() => _statusFilter = s),
                            ),
                            const SizedBox(width: 6),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (orders.isEmpty)
                      const StateBox(
                        icon: Icons.receipt_long_outlined,
                        title: 'Tidak Ada Pesanan',
                        message: 'Belum ada transaksi pada status ini.',
                      )
                    else
                      for (final d in orders) ...[
                        ShCard(
                          padding: const EdgeInsets.all(12),
                          onTap: () => _openOrderLogistics(context, d),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(child: Text('${d.id} · ${d.donorName}', style: AppText.caption.w700.forest.num)),
                                  donationBadge(d.status),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text('${d.foodName} (${d.portions} porsi)', style: AppText.bodySm.w700),
                              Text('${d.umkmName} · ${d.paymentMethod}', style: AppText.caption),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  StatusBadge(
                                    d.paymentConfirmationStatus.label,
                                    icon: paymentBadgeIcon(d.paymentConfirmationStatus),
                                    tone: paymentBadgeTone(d.paymentConfirmationStatus),
                                  ),
                                  Text(
                                    'Kurir: ${d.courier}${d.trackingNumber.isNotEmpty ? ' · Resi ${d.trackingNumber}' : ''}',
                                    style: AppText.micro.muted,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Align(
                                alignment: Alignment.centerRight,
                                child: Text(formatRupiah(d.totalAmount), style: AppText.bodySm.w800.forest.num),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                  ],
                ),
              2 => requests.isEmpty
                  ? const SingleChildScrollView(
                      child: StateBox(
                        icon: Icons.inbox_outlined,
                        title: 'Belum Ada Permintaan Penerima',
                        message: 'Permintaan makanan dari penerima manfaat akan tampil di sini.',
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                      itemCount: requests.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (_, i) => RequestRow(
                        request: requests[i],
                        showBeneficiary: true,
                        onTap: () {},
                      ),
                    ),
              _ => returns.isEmpty
                  ? const SingleChildScrollView(
                      child: StateBox(
                        icon: Icons.assignment_return_outlined,
                        title: 'Tidak Ada Pengajuan Retur',
                        message: 'Semua pengiriman berjalan baik tanpa komplain.',
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                      itemCount: returns.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        final r = returns[i];
                        return ShCard(
                          padding: const EdgeInsets.all(14),
                          onTap: () => _openReturnReview(context, r),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(child: Text('${r.code} · ${r.orderCode}', style: AppText.caption.w700.forest.num)),
                                  StatusBadge(
                                    r.status.toUpperCase(),
                                    tone: switch (r.status) {
                                      'disetujui' || 'selesai' => BadgeTone.success,
                                      'ditolak' => BadgeTone.error,
                                      _ => BadgeTone.warning,
                                    },
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text('${r.requesterName} — ${r.reason}', style: AppText.bodySm.w700),
                              const SizedBox(height: 2),
                              Text(r.detail, style: AppText.caption),
                              const SizedBox(height: 6),
                              Text('Solusi: ${r.requestedSolution} · Ketuk untuk proses', style: AppText.micro.forest),
                            ],
                          ),
                        );
                      },
                    ),
            },
          ),
        ],
      ),
    );
  }
}

class _OrderLogisticsForm extends ConsumerStatefulWidget {
  const _OrderLogisticsForm({required this.donation});
  final Donation donation;

  @override
  ConsumerState<_OrderLogisticsForm> createState() => _OrderLogisticsFormState();
}

class _OrderLogisticsFormState extends ConsumerState<_OrderLogisticsForm> {
  late DonationStatus _status = widget.donation.status;
  late String _courier = widget.donation.courier;
  late final TextEditingController _resi = TextEditingController(text: widget.donation.trackingNumber);

  @override
  void dispose() {
    _resi.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final courierNames = [
      ...{for (final c in CourierOption.options) c.name, if (_courier.isNotEmpty) _courier},
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ShDropdown<DonationStatus>(
          label: 'Status Pesanan',
          value: _status,
          items: DonationStatus.values,
          itemLabel: (s) => s.name.toUpperCase(),
          onChanged: (v) => setState(() => _status = v),
        ),
        const SizedBox(height: 12),
        ShDropdown<String>(
          label: 'Kurir Logistik',
          value: _courier.isEmpty ? courierNames.first : _courier,
          items: courierNames,
          onChanged: (v) => setState(() => _courier = v),
        ),
        const SizedBox(height: 12),
        ShTextField(
          label: 'Nomor Resi Pengiriman',
          controller: _resi,
          hint: 'SHR-JNE-26-XXXX',
        ),
        const SizedBox(height: 16),
        ShButton(
          label: 'Simpan Update Logistik',
          block: true,
          onPressed: () {
            ref.read(appStoreProvider.notifier).adminUpdateOrderLogistics(
                  widget.donation.id,
                  status: _status,
                  courier: _courier,
                  trackingNumber: _resi.text.trim(),
                );
            Navigator.of(context).pop();
            showShToast(context, 'Logistik & resi pesanan diperbarui.', ToastType.success);
          },
        ),
      ],
    );
  }
}

class _ReturnReviewForm extends ConsumerStatefulWidget {
  const _ReturnReviewForm({required this.request});
  final ReturnRequest request;

  @override
  ConsumerState<_ReturnReviewForm> createState() => _ReturnReviewFormState();
}

class _ReturnReviewFormState extends ConsumerState<_ReturnReviewForm> {
  late String _status = widget.request.status;
  late final TextEditingController _note = TextEditingController(text: widget.request.adminNote);

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('${widget.request.requesterName} · ${widget.request.reason}', style: AppText.bodySm.w700),
        const SizedBox(height: 4),
        Text(widget.request.detail, style: AppText.caption),
        const SizedBox(height: 12),
        ShDropdown<String>(
          label: 'Keputusan Status Retur',
          value: _status,
          items: const ['diajukan', 'diproses', 'disetujui', 'ditolak', 'selesai'],
          itemLabel: (s) => s.toUpperCase(),
          onChanged: (v) => setState(() => _status = v),
        ),
        const SizedBox(height: 12),
        ShTextField(
          label: 'Catatan Penanganan Admin',
          controller: _note,
          hint: 'Contoh: Paket pengganti dijadwalkan ulang bersama mitra UMKM.',
          maxLines: 3,
          minLines: 3,
        ),
        const SizedBox(height: 16),
        ShButton(
          label: 'Simpan Keputusan Retur',
          block: true,
          onPressed: () {
            ref.read(appStoreProvider.notifier).adminUpdateReturnStatus(
                  widget.request.id,
                  _status,
                  _note.text.trim(),
                );
            Navigator.of(context).pop();
            showShToast(context, 'Status pengajuan retur diperbarui.', ToastType.success);
          },
        ),
      ],
    );
  }
}
