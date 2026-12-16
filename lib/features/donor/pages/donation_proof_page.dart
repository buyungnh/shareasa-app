import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../../features/auth/state/auth_controller.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/widgets/not_found.dart';
import '../../../shared/widgets/return_request_sheet.dart';
import '../../../shared/widgets/social_share_sheet.dart';
import '../widgets/delivery_proof.dart';

/// DON-20 — Bukti Selesai & E-Struk + penilaian UMKM.
class DonationProofPage extends ConsumerStatefulWidget {
  const DonationProofPage({super.key, required this.donationId});
  final String donationId;

  @override
  ConsumerState<DonationProofPage> createState() => _DonationProofPageState();
}

class _DonationProofPageState extends ConsumerState<DonationProofPage> {
  int? _stars;
  late final _review = TextEditingController(
    text: ref.read(appStoreProvider).donationById(widget.donationId)?.proof?.review ?? '',
  );

  @override
  void dispose() {
    _review.dispose();
    super.dispose();
  }

  DonationProof _fallbackProof(Donation d) => DonationProof(
        photo: d.isFidyah ? 'assets/images/food/proof_fidyah.svg' : 'assets/images/food/proof_handover.svg',
        receivedBy: 'Koordinator Penerima Manfaat',
        deliveredAt: d.createdAt,
        location: d.umkmName,
        note: '${d.portions} porsi telah diserahkan kepada penerima manfaat.',
        verifiedCode: 'VER-${d.id.substring(d.id.length - 3)}',
      );

  @override
  Widget build(BuildContext context) {
    final d = ref.watch(appStoreProvider.select((s) => s.donationById(widget.donationId)));
    if (d == null) {
      return const NotFoundScaffold(
        title: 'Bukti Selesai',
        heading: 'Transaksi Tidak Ditemukan',
        message: 'Data transaksi tidak tersedia.',
      );
    }
    final proof = d.proof ?? _fallbackProof(d);
    final stars = _stars ?? (proof.rating > 0 ? proof.rating : 5);
    final isDonor = ref.watch(authControllerProvider.select((a) => a.role)) == AppRole.donor;

    void zoom() => showDeliveryProofViewer(context, d);

    Future<void> copyReceipt() async {
      await Clipboard.setData(ClipboardData(
        text: 'BUKTI SELESAI SHAREASA\nID: ${d.id}\nProgram: ${d.foodName}\nUMKM: ${d.umkmName}\n'
            'Porsi: ${d.portions}\nTotal: ${formatRupiah(d.totalAmount)}\n'
            'Diterima: ${proof.receivedBy} (${proof.deliveredAt})\nKode Verifikasi: ${proof.verifiedCode}',
      ));
      if (context.mounted) showShToast(context, 'Ringkasan E-Struk berhasil disalin!', ToastType.success);
    }

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: ShTopBar(
        title: d.isFidyah ? 'Bukti Selesai Fidyah' : 'Bukti Selesai Donasi',
        dark: true,
        actions: [
          ShIconButton(
            icon: Icons.chat_bubble_outline_rounded,
            style: ShIconButtonStyle.glass,
            iconSize: 18,
            tooltip: 'Chat UMKM',
            onTap: () => context.push('/chat/${d.id}'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          HeroForest(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 22),
            child: Row(
              children: [
                const IconBox(
                  icon: Icons.check_circle_outline_rounded,
                  bg: Color(0x29FFFFFF),
                  fg: AppColors.orange500,
                  size: 48,
                  iconSize: 28,
                  radius: 16,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      StatusBadge(
                        d.isFidyah ? 'Fidyah Tersalurkan Penuh' : 'Donasi Selesai Terverifikasi',
                        tone: BadgeTone.white,
                      ),
                      const SizedBox(height: 4),
                      Text(d.foodName, style: AppText.section.white),
                      Text(
                        'Kode Bukti: ${proof.verifiedCode} · ${proof.deliveredAt}',
                        style: AppText.caption.copyWith(color: const Color(0xD1FFFFFF)),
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
                ShCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.photo_camera_outlined, size: 17, color: AppColors.forest700),
                          const SizedBox(width: 8),
                          Expanded(child: Text('Foto Bukti Penyerahan', style: AppText.cardTitle)),
                          if (proof.allPhotos.length > 1) ...[
                            StatusBadge('${proof.allPhotos.length} Foto', tone: BadgeTone.forest),
                            const SizedBox(width: 6),
                          ],
                          const StatusBadge('Terverifikasi', tone: BadgeTone.success),
                        ],
                      ),
                      const SizedBox(height: 12),
                      GestureDetector(
                        onTap: zoom,
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border.all(color: AppColors.border),
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Stack(
                            children: [
                              FoodImage(proof.photo, height: 196, width: double.infinity, background: AppColors.cream50),
                              Positioned(
                                top: 10,
                                right: 10,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: const Color(0xD1163B2C),
                                    borderRadius: BorderRadius.circular(AppRadius.pill),
                                  ),
                                  child: Text('Lihat Bukti Pengiriman', style: AppText.micro.w700.white),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (proof.allPhotos.length > 1) ...[
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 62,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: [
                              for (var i = 0; i < proof.allPhotos.length; i++)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(AppRadius.md),
                                    onTap: () => showDeliveryProofViewer(context, d, initialIndex: i),
                                    child: Container(
                                      width: 62,
                                      height: 62,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(AppRadius.md),
                                        border: Border.all(color: AppColors.border),
                                      ),
                                      child: FoodImage(
                                        proof.allPhotos[i],
                                        radius: 10,
                                        background: AppColors.cream50,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      KvRow(label: 'Diterima Oleh', value: proof.receivedBy),
                      KvRow(label: 'Waktu Penyerahan', value: proof.deliveredAt),
                      KvRow(label: 'Lokasi Penyaluran', value: proof.location, last: true),
                      const SizedBox(height: 12),
                      ShCard(
                        soft: true,
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('CATATAN PENYALURAN UMKM', style: AppText.micro.muted),
                            const SizedBox(height: 4),
                            Text(proof.note, style: AppText.caption.withColor(AppColors.textPrimary)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    border: Border.all(color: AppColors.borderStrong, width: 1.5),
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const AppLogoBox(size: 26, radius: 6, padding: 1, shadow: false),
                          const SizedBox(width: 8),
                          Expanded(child: Text('E-Struk Resmi Shareasa', style: AppText.bodySm.w700)),
                          Text(d.id, style: AppText.micro.forest.num),
                        ],
                      ),
                      const Divider(height: 16),
                      KvRow(label: 'Nama Donatur', value: d.donorName),
                      KvRow(label: 'Mitra UMKM', value: d.umkmName),
                      KvRow(label: 'Jumlah Porsi', value: '${d.portions} Porsi'),
                      if (d.fidyahDays > 0)
                        KvRow(
                          label: 'Kewajiban Fidyah',
                          value: '${d.fidyahDays} Hari (${d.fidyahPeople > 0 ? d.fidyahPeople : 1} Orang)',
                        ),
                      KvRow(label: 'Metode Pembayaran', value: d.paymentMethod),
                      KvRow(
                        label: 'Total Transaksi',
                        value: formatRupiah(d.totalAmount),
                        valueStyle: AppText.section.forest.num,
                        last: true,
                      ),
                      if (d.niat.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text('Niat: "${d.niat}"', style: AppText.caption.copyWith(fontStyle: FontStyle.italic)),
                      ],
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: ShButton(
                              label: 'Salin Bukti E-Struk',
                              icon: Icons.download_rounded,
                              variant: ShButtonVariant.secondary,
                              small: true,
                              block: true,
                              onPressed: copyReceipt,
                            ),
                          ),
                          const SizedBox(width: 8),
                          ShButton(
                            label: 'Bagikan',
                            icon: Icons.share_outlined,
                            variant: ShButtonVariant.outline,
                            small: true,
                            onPressed: () => showSocialShareSheet(
                              context,
                              ref,
                              title: 'Bukti Berbagi Shareasa (${d.id})',
                              description:
                                  'Alhamdulillah ${d.portions} porsi ${d.foodName} melalui ${d.umkmName} telah tersalurkan!',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ShButton(
                        label: 'Ajukan Retur / Komplain',
                        icon: Icons.assignment_return_outlined,
                        variant: ShButtonVariant.ghost,
                        small: true,
                        block: true,
                        onPressed: () => showReturnRequestSheet(context, orderCode: d.id),
                      ),
                    ],
                  ),
                ),
                if (isDonor) ...[
                  const SizedBox(height: 16),
                  ShCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          proof.rating > 0 ? 'Penilaian Anda untuk Mitra UMKM' : 'Beri Penilaian Mitra UMKM',
                          style: AppText.cardTitle,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 4),
                        Text(d.umkmName, style: AppText.caption, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (var n = 1; n <= 5; n++)
                              IconButton(
                                tooltip: '$n bintang',
                                onPressed: () => setState(() => _stars = n),
                                icon: Icon(
                                  n <= stars ? Icons.star_rounded : Icons.star_outline_rounded,
                                  size: 30,
                                  color: n <= stars ? AppColors.orange500 : AppColors.brown200,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _review,
                          maxLines: 3,
                          style: AppText.body,
                          decoration: shInputDecoration(
                            hint: 'Tulis ulasan pengalaman berbagi bersama mitra UMKM ini...',
                          ),
                        ),
                        const SizedBox(height: 12),
                        ShButton(
                          label: proof.rating > 0 ? 'Perbarui Ulasan' : 'Kirim Penilaian',
                          small: true,
                          block: true,
                          onPressed: () {
                            ref.read(appStoreProvider.notifier).rateDonation(d.id, stars, _review.text.trim());
                            showShToast(context, 'Terima kasih! Penilaian Anda tersimpan.', ToastType.success);
                          },
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: ShButton(
                        label: 'Chat UMKM',
                        icon: Icons.chat_bubble_outline_rounded,
                        variant: ShButtonVariant.outline,
                        block: true,
                        onPressed: () => context.push('/chat/${d.id}'),
                      ),
                    ),
                    if (isDonor) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: ShButton(
                          label: 'Lihat Peta',
                          icon: Icons.location_on_outlined,
                          variant: ShButtonVariant.secondary,
                          block: true,
                          onPressed: () => context.push('/donor/donation/${d.id}/track'),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
