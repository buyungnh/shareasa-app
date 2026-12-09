import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/widgets/payment_proof_picker.dart';
import '../../../shared/widgets/payment_simulation.dart';

/// DON-07 — Konfirmasi Donasi → spinner → buat donasi → ke Status.
class DonationConfirmPage extends ConsumerStatefulWidget {
  const DonationConfirmPage({super.key});

  @override
  ConsumerState<DonationConfirmPage> createState() => _DonationConfirmPageState();
}

class _DonationConfirmPageState extends ConsumerState<DonationConfirmPage> {
  bool _processing = false;

  Future<void> _submit() async {
    setState(() => _processing = true);
    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (!mounted) return;
    final donation = ref.read(appStoreProvider.notifier).confirmDonation();
    showShToast(
      context,
      donation.hasPaymentProof
          ? 'Donasi & bukti pembayaran dikirim ke Panel Admin untuk konfirmasi!'
          : (donation.isSimulated
              ? 'Donasi tercatat (pembayaran simulasi).'
              : 'Alhamdulillah, donasi berhasil dikirim!'),
      ToastType.success,
    );
    // Ganti tumpukan alur donasi dengan layar status.
    context.go('/donor/discover');
    context.push('/donor/donation/${donation.id}/status');
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appStoreProvider);
    final d = data.donationDraft;
    final isDirect = d.mode == DonationMode.directFood;
    final food = data.foodById(d.foodId);
    final umkm = food == null ? null : data.umkmById(food.umkmId);
    final courier = CourierOption.byId(d.courierId);
    final subtotal = isDirect ? 0 : (food?.pricePerPortion ?? 0) * d.portions;
    final voucher = d.voucherCode.isEmpty ? null : data.voucherByCode(d.voucherCode);
    final discount = isDirect ? 0 : (voucher?.calculateDiscount(subtotal, courier.fee) ?? d.discountAmount);
    final total = isDirect ? 0 : (subtotal - discount + courier.fee).clamp(0, 999999999);
    final foodName = isDirect ? d.customFoodName : (food?.name ?? '');

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: ShTopBar(title: 'Konfirmasi Donasi', back: !_processing),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: _processing
            ? const ProcessingView(
                title: 'Memproses Donasi Anda...',
                subtitle: 'Menghubungkan dengan mitra UMKM lokal',
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!isDirect) ...[
                    PaymentSimulationCard(
                      method: d.paymentMethod,
                      amount: total,
                      recipientLabel: umkm == null ? 'Donasi Shareasa' : 'Sponsor · ${umkm.name}',
                    ),
                    const SizedBox(height: 14),
                    PaymentProofPicker(
                      imagePath: d.paymentProofPath,
                      note: d.paymentNote,
                      onImageChanged: (path) => ref
                          .read(appStoreProvider.notifier)
                          .updateDonationDraft((x) => x.copyWith(paymentProofPath: path)),
                      onNoteChanged: (note) => ref
                          .read(appStoreProvider.notifier)
                          .updateDonationDraft((x) => x.copyWith(paymentNote: note)),
                    ),
                    const SizedBox(height: 14),
                  ],
                  ShCard(
                    child: Column(
                      children: [
                        if (isDirect) ...[
                          Container(
                            width: 68,
                            height: 68,
                            decoration: BoxDecoration(color: AppColors.sage100, borderRadius: BorderRadius.circular(22)),
                            child: const Icon(Icons.card_giftcard_rounded, size: 32, color: AppColors.forest700),
                          ),
                          const SizedBox(height: 12),
                        ],
                        Text('Konfirmasi Penyaluran Donasi', style: AppText.title, textAlign: TextAlign.center),
                        const SizedBox(height: 10),
                        Text.rich(
                          TextSpan(
                            style: AppText.bodySm.secondary,
                            children: [
                              const TextSpan(text: 'Anda akan mendonasikan '),
                              TextSpan(
                                text: '${d.portions} porsi $foodName',
                                style: AppText.bodySm.w700.withColor(AppColors.textPrimary),
                              ),
                              if (isDirect)
                                const TextSpan(text: ' melalui titik penjemputan Shareasa.')
                              else ...[
                                const TextSpan(text: ' melalui '),
                                TextSpan(
                                  text: umkm?.name ?? '',
                                  style: AppText.bodySm.w700.withColor(AppColors.textPrimary),
                                ),
                                const TextSpan(text: ' sebesar '),
                                TextSpan(text: formatRupiah(total), style: AppText.bodySm.w700.forest),
                                const TextSpan(text: '.'),
                              ],
                            ],
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 18),
                        ShButton(
                          label: isDirect
                              ? 'Konfirmasi & Kirim Donasi'
                              : (d.paymentProofPath.isNotEmpty
                                  ? 'Kirim Donasi & Bukti Bayar (${d.paymentMethod})'
                                  : 'Bayar Sekarang (${d.paymentMethod} · Simulasi)'),
                          block: true,
                          onPressed: _submit,
                        ),
                        const SizedBox(height: 8),
                        ShButton(
                          label: 'Periksa Kembali',
                          variant: ShButtonVariant.ghost,
                          block: true,
                          onPressed: () => context.pop(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class ProcessingView extends StatelessWidget {
  const ProcessingView({super.key, required this.title, required this.subtitle});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
      child: Column(
        children: [
          const SizedBox(
            width: 34,
            height: 34,
            child: CircularProgressIndicator(strokeWidth: 3.5, backgroundColor: AppColors.sage200),
          ),
          const SizedBox(height: 16),
          Text(title, style: AppText.section, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(subtitle, style: AppText.caption, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

