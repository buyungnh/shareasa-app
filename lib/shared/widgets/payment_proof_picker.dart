import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/utils/formatters.dart';
import '../../core/widgets/widgets.dart';
import '../models/models.dart';
import '../state/app_store.dart';

BadgeTone paymentBadgeTone(PaymentConfirmationStatus s) => switch (s) {
      PaymentConfirmationStatus.confirmed => BadgeTone.success,
      PaymentConfirmationStatus.awaitingConfirmation => BadgeTone.warning,
      PaymentConfirmationStatus.rejected => BadgeTone.error,
      PaymentConfirmationStatus.awaitingUpload => BadgeTone.warning,
      PaymentConfirmationStatus.simulated => BadgeTone.info,
      PaymentConfirmationStatus.notRequired => BadgeTone.neutral,
    };

IconData paymentBadgeIcon(PaymentConfirmationStatus s) => switch (s) {
      PaymentConfirmationStatus.confirmed => Icons.verified_rounded,
      PaymentConfirmationStatus.awaitingConfirmation => Icons.hourglass_top_rounded,
      PaymentConfirmationStatus.rejected => Icons.error_outline_rounded,
      PaymentConfirmationStatus.awaitingUpload => Icons.upload_file_outlined,
      PaymentConfirmationStatus.simulated => Icons.science_outlined,
      PaymentConfirmationStatus.notRequired => Icons.check_circle_outline_rounded,
    };

/// Kartu pemilih & pratinjau foto bukti pembayaran untuk dikirim ke Panel Admin.
class PaymentProofPicker extends StatefulWidget {
  const PaymentProofPicker({
    super.key,
    required this.imagePath,
    required this.note,
    required this.onImageChanged,
    required this.onNoteChanged,
    this.title = 'Unggah Screenshot Bukti Bayar QRIS',
  });

  final String imagePath;
  final String note;
  final ValueChanged<String> onImageChanged;
  final ValueChanged<String> onNoteChanged;
  final String title;

  @override
  State<PaymentProofPicker> createState() => _PaymentProofPickerState();
}

class _PaymentProofPickerState extends State<PaymentProofPicker> {
  late final TextEditingController _noteCtrl;
  bool _picking = false;

  @override
  void initState() {
    super.initState();
    _noteCtrl = TextEditingController(text: widget.note);
  }

  @override
  void didUpdateWidget(covariant PaymentProofPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.note != _noteCtrl.text && widget.note.isEmpty && oldWidget.note.isNotEmpty) {
      _noteCtrl.text = '';
    }
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    setState(() => _picking = true);
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1400,
        imageQuality: 85,
      );
      if (file != null && mounted) {
        widget.onImageChanged(file.path);
      }
    } catch (_) {
      if (mounted) {
        showShToast(context, 'Gagal memilih gambar dari perangkat.', ToastType.error);
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _previewLocal() {
    if (widget.imagePath.isEmpty) return;
    showShModal<void>(
      context,
      title: 'Pratinjau Bukti Pembayaran',
      body: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 360),
              child: InteractiveViewer(
                child: FoodImage(widget.imagePath, fit: BoxFit.contain, radius: 12),
              ),
            ),
          ),
          if (widget.note.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('Catatan: ${widget.note}', style: AppText.caption),
          ],
        ],
      ),
      actionsBuilder: (ctx) => [
        ShButton(label: 'Tutup', variant: ShButtonVariant.secondary, onPressed: () => Navigator.of(ctx).pop()),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasImage = widget.imagePath.isNotEmpty;
    return ShCard(
      soft: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const IconBox(
                icon: Icons.receipt_long_rounded,
                bg: AppColors.sage100,
                fg: AppColors.forest700,
                size: 36,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.title, style: AppText.bodySm.w700),
                    const SizedBox(height: 2),
                    Text(
                      'Unggah screenshot bukti transfer QRIS agar Admin & Pemilik UMKM dapat memverifikasi pembayaran Anda.',
                      style: AppText.micro.secondary,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (hasImage) ...[
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: _previewLocal,
              child: Stack(
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 150,
                    child: FoodImage(widget.imagePath, radius: 12, fit: BoxFit.cover),
                  ),
                  Positioned(
                    right: 8,
                    top: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xBB0F172A),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.zoom_in_rounded, size: 14, color: AppColors.white),
                          const SizedBox(width: 4),
                          Text('Perbesar', style: AppText.micro.white),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ShButton(
                label: hasImage ? 'Ganti Screenshot Bukti' : 'Unggah Screenshot Bukti (Galeri)',
                icon: Icons.upload_file_rounded,
                variant: hasImage ? ShButtonVariant.secondary : ShButtonVariant.outline,
                small: true,
                loading: _picking,
                onPressed: _pickImage,
              ),
              if (hasImage)
                ShButton(
                  label: 'Hapus',
                  icon: Icons.delete_outline_rounded,
                  variant: ShButtonVariant.ghost,
                  small: true,
                  onPressed: () => widget.onImageChanged(''),
                ),
            ],
          ),
          const SizedBox(height: 10),
          ShTextField(
            label: 'No. Referensi / Catatan Bayar (Opsional)',
            controller: _noteCtrl,
            hint: 'Misal: Bayar QRIS a.n Nadia · Ref 88412',
            onChanged: widget.onNoteChanged,
          ),
        ],
      ),
    );
  }
}

/// Banner status konfirmasi pembayaran pada detail transaksi donatur.
class PaymentProofStatusBanner extends StatelessWidget {
  const PaymentProofStatusBanner({
    super.key,
    required this.donation,
    required this.onUpload,
    required this.onPreview,
  });

  final Donation donation;
  final VoidCallback onUpload;
  final VoidCallback onPreview;

  static BadgeTone _partyTone(PaymentPartyApproval p) => switch (p) {
        PaymentPartyApproval.approved => BadgeTone.success,
        PaymentPartyApproval.rejected => BadgeTone.error,
        PaymentPartyApproval.pending => BadgeTone.warning,
      };

  @override
  Widget build(BuildContext context) {
    if (donation.isDirect) return const SizedBox.shrink();
    final payStatus = donation.paymentConfirmationStatus;

    return ShCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.verified_user_outlined, size: 18, color: AppColors.forest700),
              const SizedBox(width: 8),
              Expanded(child: Text('Verifikasi Pembayaran', style: AppText.cardTitle)),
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
          const SizedBox(height: 10),
          if (payStatus != PaymentConfirmationStatus.simulated &&
              payStatus != PaymentConfirmationStatus.awaitingUpload &&
              payStatus != PaymentConfirmationStatus.notRequired) ...[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                StatusBadge(
                  'Admin: ${donation.adminPaymentApproval.label}',
                  tone: _partyTone(donation.adminPaymentApproval),
                ),
                StatusBadge(
                  'UMKM: ${donation.umkmPaymentApproval.label}',
                  tone: _partyTone(donation.umkmPaymentApproval),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          if (payStatus == PaymentConfirmationStatus.rejected) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.errorBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFF5B7B7)),
              ),
              child: Text(
                'Alasan penolakan: ${donation.paymentRejectionReason.isEmpty ? 'Bukti pembayaran tidak valid atau buram.' : donation.paymentRejectionReason}',
                style: AppText.caption.withColor(AppColors.error),
              ),
            ),
            const SizedBox(height: 10),
          ] else if (payStatus == PaymentConfirmationStatus.awaitingConfirmation) ...[
            Text(
              donation.adminPaymentApproval == PaymentPartyApproval.approved
                  ? 'Admin Shareasa sudah ACC. Menunggu ACC dari ${donation.umkmName} agar status menjadi Lunas.'
                  : donation.umkmPaymentApproval == PaymentPartyApproval.approved
                      ? '${donation.umkmName} sudah ACC. Menunggu ACC dari Admin Shareasa agar status menjadi Lunas.'
                      : 'Bukti pembayaran Anda sedang menunggu ACC dari Admin Shareasa & ${donation.umkmName}.',
              style: AppText.caption,
            ),
            const SizedBox(height: 10),
          ] else if (payStatus == PaymentConfirmationStatus.confirmed) ...[
            Text(
              'Pembayaran telah dikonfirmasi lunas oleh Admin & ${donation.umkmName}${donation.paymentConfirmedAt.isNotEmpty ? ' (${donation.paymentConfirmedAt})' : ''}.',
              style: AppText.caption.withColor(AppColors.success),
            ),
            const SizedBox(height: 10),
          ] else ...[
            Text(
              'Belum ada bukti pembayaran yang diunggah untuk transaksi ini. Unggah struk agar Admin & UMKM dapat mengonfirmasi status Lunas.',
              style: AppText.caption,
            ),
            const SizedBox(height: 10),
          ],
          if (donation.hasPaymentProof) ...[
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onPreview,
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.sage50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    FoodImage(donation.paymentProofUrl, width: 64, height: 64, radius: 10),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Bukti Pembayaran Terunggah', style: AppText.bodySm.w700),
                          if (donation.paymentNote.isNotEmpty)
                            Text(donation.paymentNote, style: AppText.caption, maxLines: 2, overflow: TextOverflow.ellipsis),
                          if (donation.paymentUploadedAt.isNotEmpty)
                            Text('Diunggah: ${donation.paymentUploadedAt}', style: AppText.micro.muted),
                        ],
                      ),
                    ),
                    const Icon(Icons.open_in_new_rounded, size: 18, color: AppColors.forest700),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (donation.needsPaymentUpload)
            ShButton(
              label: donation.hasPaymentProof ? 'Kirim Ulang Bukti Pembayaran' : 'Unggah & Kirim Bukti Bayar',
              icon: Icons.upload_file_rounded,
              variant: payStatus == PaymentConfirmationStatus.rejected
                  ? ShButtonVariant.primary
                  : ShButtonVariant.outline,
              small: true,
              block: true,
              onPressed: onUpload,
            ),
        ],
      ),
    );
  }
}

/// Modal pratinjau foto bukti pembayaran ukuran penuh + detail transaksi.
void showPaymentProofPreview(BuildContext context, Donation d) {
  showShModal<void>(
    context,
    title: 'Bukti Pembayaran ${d.id}',
    body: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (d.hasPaymentProof)
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 360),
              child: InteractiveViewer(
                child: FoodImage(d.paymentProofUrl, fit: BoxFit.contain, radius: 12),
              ),
            ),
          )
        else
          const StateBox(
            icon: Icons.image_not_supported_outlined,
            title: 'Belum Ada Foto',
            message: 'Donatur belum mengunggah foto bukti pembayaran.',
          ),
        const SizedBox(height: 12),
        KvRow(label: 'Donatur', value: d.donorName),
        KvRow(label: 'Metode', value: d.paymentMethod),
        KvRow(label: 'Nominal', value: formatRupiah(d.totalAmount)),
        if (d.paymentNote.isNotEmpty) KvRow(label: 'Catatan Bayar', value: d.paymentNote),
        KvRow(label: 'Status Bayar', value: d.paymentConfirmationStatus.label, last: true),
      ],
    ),
    actionsBuilder: (ctx) => [
      ShButton(label: 'Tutup', variant: ShButtonVariant.secondary, onPressed: () => Navigator.of(ctx).pop()),
    ],
  );
}

/// Bottom sheet untuk mengunggah / mengirim ulang bukti pembayaran transaksi yang sudah dibuat.
Future<void> showUploadPaymentProofSheet(BuildContext context, WidgetRef ref, Donation d) {
  return showShSheet<void>(
    context,
    title: 'Kirim Bukti Pembayaran ${d.id}',
    builder: (ctx) => _UploadPaymentProofSheetBody(donation: d, ref: ref),
  );
}

class _UploadPaymentProofSheetBody extends StatefulWidget {
  const _UploadPaymentProofSheetBody({required this.donation, required this.ref});
  final Donation donation;
  final WidgetRef ref;

  @override
  State<_UploadPaymentProofSheetBody> createState() => _UploadPaymentProofSheetBodyState();
}

class _UploadPaymentProofSheetBodyState extends State<_UploadPaymentProofSheetBody> {
  late String _proofPath;
  late String _note;

  @override
  void initState() {
    super.initState();
    _proofPath = widget.donation.paymentProofUrl;
    _note = widget.donation.paymentNote;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Tagihan ${widget.donation.paymentMethod}: ${formatRupiah(widget.donation.totalAmount)}',
          style: AppText.bodySm.w700.forest,
        ),
        const SizedBox(height: 10),
        PaymentProofPicker(
          imagePath: _proofPath,
          note: _note,
          title: 'Pilih Bukti Pembayaran QRIS',
          onImageChanged: (v) => setState(() => _proofPath = v),
          onNoteChanged: (v) => _note = v,
        ),
        const SizedBox(height: 16),
        ShButton(
          label: 'Kirim Bukti Pembayaran',
          icon: Icons.send_rounded,
          block: true,
          onPressed: () {
            if (_proofPath.isEmpty) {
              showShToast(context, 'Pilih foto bukti pembayaran terlebih dahulu.', ToastType.warning);
              return;
            }
            widget.ref.read(appStoreProvider.notifier).submitPaymentProof(
                  widget.donation.id,
                  proofPath: _proofPath,
                  note: _note,
                );
            Navigator.of(context).pop();
            showShToast(
              context,
              'Bukti pembayaran ${widget.donation.id} dikirim ke Admin & UMKM!',
              ToastType.success,
            );
          },
        ),
      ],
    );
  }
}
