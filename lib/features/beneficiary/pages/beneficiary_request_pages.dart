import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/utils/maps.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/data/sync_service.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/not_found.dart';
import '../../../shared/widgets/status.dart';
import '../../../shared/widgets/transaction_feedback.dart';
import 'beneficiary_catalog_pages.dart' show myRequests;

const pickupSlots = ['Hari Ini, 11.30 – 13.00 WIB', 'Hari Ini, 13.00 – 15.00 WIB', 'Hari Ini, 15.30 – 17.30 WIB'];

/// Batas porsi per permintaan: `min(3, stok)` (aturan prototipe).
int maxRequestPortions(FoodProduct food) => min(3, max(1, food.stockAvailable));

/// PEN-07 — Formulir Permintaan.
class RequestFormPage extends ConsumerStatefulWidget {
  const RequestFormPage({super.key});

  @override
  ConsumerState<RequestFormPage> createState() => _RequestFormPageState();
}

class _RequestFormPageState extends ConsumerState<RequestFormPage> {
  late final _note = TextEditingController(text: ref.read(appStoreProvider).requestDraft.note);

  @override
  void initState() {
    super.initState();
    final d = ref.read(appStoreProvider).requestDraft;
    if (!pickupSlots.contains(d.pickupSlot)) {
      Future.microtask(
        () => ref.read(appStoreProvider.notifier).updateRequestDraft((d) => d.copyWith(pickupSlot: pickupSlots.first)),
      );
    }
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appStoreProvider);
    final store = ref.read(appStoreProvider.notifier);
    final d = data.requestDraft;
    final food = data.foodById(d.foodId);
    if (food == null) {
      return const NotFoundScaffold(
        title: 'Formulir Permintaan',
        heading: 'Makanan Tidak Ditemukan',
        message: 'Pilih makanan dari katalog terlebih dahulu.',
        actionLabel: 'Ke Katalog',
        actionRoute: '/beneficiary/catalog',
      );
    }
    final umkm = data.umkmById(food.umkmId);
    final maxP = maxRequestPortions(food);

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Formulir Permintaan'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          ShCard(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                FoodImage(food.image, width: 68, height: 68, radius: AppRadius.md),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(food.name, style: AppText.cardTitle),
                      const SizedBox(height: 4),
                      Text(umkm?.name ?? '', style: AppText.caption),
                      const SizedBox(height: 4),
                      StatusBadge('Tersisa ${food.stockAvailable} porsi', tone: BadgeTone.success),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          ShCard(
            soft: true,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Jumlah Porsi Dibutuhkan', style: AppText.bodySm.w700),
                      Text('Maksimal $maxP porsi agar merata', style: AppText.caption),
                    ],
                  ),
                ),
                ShStepper(
                  value: d.portions.clamp(1, maxP),
                  min: 1,
                  max: maxP,
                  onChanged: (v) => store.updateRequestDraft((d) => d.copyWith(portions: v)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const ShFieldLabel('Pilih Waktu Pengambilan'),
          const SizedBox(height: 8),
          for (final slot in pickupSlots) ...[
            OptionCard(
              selected: d.pickupSlot == slot,
              title: slot,
              onTap: () => store.updateRequestDraft((d) => d.copyWith(pickupSlot: slot)),
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 8),
          ShTextField(
            label: 'Catatan untuk UMKM (Opsional)',
            controller: _note,
            hint: 'Contoh: Tidak pedas untuk anak-anak.',
            maxLines: 3,
            minLines: 3,
          ),
          const SizedBox(height: 20),
          ShButton(
            label: 'Tinjau Ringkasan Permintaan',
            block: true,
            onPressed: () {
              store.updateRequestDraft(
                (d) => d.copyWith(note: _note.text.trim(), portions: d.portions.clamp(1, maxP)),
              );
              context.push('/beneficiary/request/summary');
            },
          ),
        ],
      ),
    );
  }
}

/// PEN-08 — Ringkasan Permintaan → kirim.
class RequestSummaryPage extends ConsumerWidget {
  const RequestSummaryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appStoreProvider);
    final d = data.requestDraft;
    final food = data.foodById(d.foodId);
    final umkm = food == null ? null : data.umkmById(food.umkmId);
    if (food == null || umkm == null) {
      return const NotFoundScaffold(
        title: 'Ringkasan Permintaan',
        heading: 'Data Tidak Lengkap',
        message: 'Silakan ulangi dari katalog makanan.',
        actionLabel: 'Ke Katalog',
        actionRoute: '/beneficiary/catalog',
      );
    }

    void submit() {
      if (!food.isClaimable || d.portions > food.stockAvailable) {
        showShToast(context, 'Stok tidak mencukupi. Kurangi porsi atau pilih makanan lain.', ToastType.error);
        return;
      }
      final req = ref.read(appStoreProvider.notifier).submitFoodRequest();
      showShToast(context, 'Permintaan berhasil dikirim!', ToastType.success);
      context.go('/beneficiary/history');
      context.push('/beneficiary/request/confirm/${req.id}');
    }

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Ringkasan Permintaan'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          ShCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const StatusBadge('Pengambilan Mandiri di UMKM'),
                const SizedBox(height: 8),
                Text(food.name, style: AppText.title),
                const Divider(height: 24),
                KvRow(label: 'Nama Penerima', value: data.profileOf(AppRole.beneficiary).name),
                KvRow(label: 'Jumlah Porsi', value: '${d.portions} Porsi'),
                KvRow(label: 'Lokasi UMKM', value: umkm.name),
                KvRow(label: 'Alamat', value: umkm.address),
                KvRow(label: 'Waktu Pengambilan', value: d.pickupSlot),
                KvRow(label: 'Biaya', value: 'Gratis (Rp 0)', valueStyle: AppText.bodySm.w700.success, last: true),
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
          ShCard(
            soft: true,
            child: Text(
              'Dengan mengirim permintaan, Anda bersedia mengambil makanan sesuai waktu yang dipilih dan menunjukkan kode pengambilan kepada mitra UMKM.',
              style: AppText.caption,
            ),
          ),
        ],
      ),
      bottomNavigationBar: StickyFooter(
        child: ShButton(label: 'Kirim Permintaan Makanan', block: true, onPressed: submit),
      ),
    );
  }
}

/// Kotak kode pengambilan besar `SHR-XXXX`.
class PickupCodeBox extends StatelessWidget {
  const PickupCodeBox({super.key, required this.code, this.label = 'KODE PENGAMBILAN'});
  final String code;
  final String label;

  @override
  Widget build(BuildContext context) {
    return ShCard(
      soft: true,
      child: SizedBox(
        width: double.infinity,
        child: Column(
          children: [
            Text(label, style: AppText.micro.muted),
            const SizedBox(height: 4),
            Text(code, style: AppText.display.forest.num.copyWith(letterSpacing: 2)),
          ],
        ),
      ),
    );
  }
}

/// PEN-09 — Permintaan Terkirim.
class RequestConfirmPage extends ConsumerWidget {
  const RequestConfirmPage({super.key, required this.requestId});
  final String requestId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(appStoreProvider.select((s) => s.requestById(requestId)));
    if (r == null) {
      return const NotFoundScaffold(
        title: 'Permintaan Terkirim',
        heading: 'Permintaan Tidak Ditemukan',
        message: 'Data permintaan tidak tersedia.',
        actionLabel: 'Ke Beranda',
        actionRoute: '/beneficiary/home',
      );
    }
    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Permintaan Terkirim', back: false),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          ShCard(
            child: Column(
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(color: AppColors.successBg, borderRadius: BorderRadius.circular(22)),
                  child: const Icon(Icons.check_circle_outline_rounded, size: 34, color: AppColors.success),
                ),
                const SizedBox(height: 12),
                Text('Permintaan Berhasil Diajukan', style: AppText.title, textAlign: TextAlign.center),
                const SizedBox(height: 8),
                Text(
                  'Mitra UMKM sedang meninjau permintaan Anda. Simpan kode pengambilan berikut:',
                  style: AppText.bodySm.secondary,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                PickupCodeBox(code: r.pickupCode),
              ],
            ),
          ),
          const SizedBox(height: 16),
          ShButton(
            label: 'Pantau Status Permintaan',
            block: true,
            onPressed: () => context.pushReplacement('/beneficiary/request/${r.id}/status'),
          ),
          const SizedBox(height: 8),
          ShButton(
            label: 'Lihat Info & QR Pengambilan',
            variant: ShButtonVariant.secondary,
            block: true,
            onPressed: () => context.pushReplacement('/beneficiary/request/${r.id}/pickup'),
          ),
          const SizedBox(height: 8),
          ShButton(
            label: 'Kembali ke Beranda',
            variant: ShButtonVariant.ghost,
            block: true,
            onPressed: () => context.go('/beneficiary/home'),
          ),
        ],
      ),
    );
  }
}

/// PEN-10 — Status Permintaan (Diajukan → Disetujui → Siap Diambil → Diterima).
class RequestStatusPage extends ConsumerWidget {
  const RequestStatusPage({super.key, required this.requestId});
  final String requestId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(appStoreProvider.select((s) => s.requestById(requestId)));
    if (r == null) {
      return const NotFoundScaffold(
        title: 'Status Permintaan',
        heading: 'Permintaan Tidak Ditemukan',
        message: 'Data permintaan tidak tersedia.',
      );
    }
    const order = [RequestStatus.submitted, RequestStatus.approved, RequestStatus.ready, RequestStatus.received];
    final cur = order.indexOf(r.status);
    final steps = [
      ('Permintaan Diajukan', 'Terkirim ke mitra UMKM tujuan'),
      ('Disetujui UMKM', 'UMKM telah mengonfirmasi ketersediaan porsi'),
      ('Siap Diambil', 'Paket siap diambil dengan kode ${r.pickupCode}'),
      ('Makanan Diterima', 'Konfirmasi penerimaan selesai'),
    ];

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Status Permintaan'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          ShCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(r.id, style: AppText.caption.num)),
                    requestBadge(r.status),
                  ],
                ),
                const SizedBox(height: 8),
                Text(r.foodName, style: AppText.title),
                const SizedBox(height: 4),
                Text('${r.umkmName} · ${r.portions} porsi', style: AppText.caption),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (r.status == RequestStatus.rejected)
            ShCard(
              color: AppColors.errorBg,
              borderColor: const Color(0x33C94040),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Permintaan Ditolak UMKM', style: AppText.cardTitle.error),
                  const SizedBox(height: 4),
                  Text(
                    r.rejectionReason.isEmpty ? 'Stok makanan sudah habis.' : r.rejectionReason,
                    style: AppText.bodySm,
                  ),
                  const SizedBox(height: 12),
                  ShButton(
                    label: 'Cari Makanan Lain',
                    small: true,
                    onPressed: () => context.go('/beneficiary/catalog'),
                  ),
                ],
              ),
            )
          else ...[
            ShCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Progres Permintaan', style: AppText.cardTitle),
                  const SizedBox(height: 16),
                  ShTimeline(
                    entries: [
                      for (var i = 0; i < steps.length; i++)
                        TimelineEntry(
                          title: steps[i].$1,
                          description: steps[i].$2,
                          state: i == cur && r.status != RequestStatus.received
                              ? TimelineState.current
                              : i <= cur
                                  ? TimelineState.done
                                  : TimelineState.upcoming,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            ShButton(
              label: 'Buka Info & Kode Pengambilan',
              icon: Icons.qr_code_2_rounded,
              block: true,
              onPressed: () => context.push('/beneficiary/request/${r.id}/pickup'),
            ),
          ],
          const SizedBox(height: 10),
          ShButton(
            label: 'Chat Mitra UMKM',
            icon: Icons.chat_bubble_outline_rounded,
            variant: ShButtonVariant.secondary,
            block: true,
            onPressed: () => context.push('/chat/${r.id}?channel=umkm_beneficiary'),
          ),
          if (r.hasLinkedDonor) ...[
            const SizedBox(height: 8),
            ShButton(
              label: 'Chat Donatur (${r.donorName})',
              icon: Icons.chat_bubble_outline_rounded,
              variant: ShButtonVariant.outline,
              block: true,
              onPressed: () => context.push('/chat/${r.id}?channel=donor_beneficiary'),
            ),
          ],
          if (r.status != RequestStatus.submitted) ...[
            const SizedBox(height: 16),
            TransactionFeedbackCard(txId: r.id, viewer: AppRole.beneficiary),
          ],
        ],
      ),
    );
  }
}

/// PEN-11 — Informasi Pengambilan (QR + kode + konfirmasi terima).
class PickupInfoPage extends ConsumerWidget {
  const PickupInfoPage({super.key, required this.requestId});
  final String requestId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(appStoreProvider.select((s) => s.requestById(requestId)));
    if (r == null) {
      return const NotFoundScaffold(
        title: 'Info Pengambilan',
        heading: 'Data Tidak Ditemukan',
        message: 'Kode pengambilan tidak ditemukan.',
      );
    }
    final canConfirm = r.status != RequestStatus.received && r.status != RequestStatus.rejected;

    Future<void> confirmReceived() async {
      final ok = await showShConfirm(
        context,
        title: 'Konfirmasi Penerimaan',
        message: 'Apakah Anda sudah menerima ${r.portions} porsi ${r.foodName} dari ${r.umkmName}?',
        confirmLabel: 'Ya, Sudah Diterima',
      );
      if (!ok || !context.mounted) return;
      ref.read(appStoreProvider.notifier).setRequestStatus(r.id, RequestStatus.received);
      showShToast(context, 'Terima kasih! Penerimaan makanan tercatat.', ToastType.success);
      context.go('/beneficiary/history');
    }

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Informasi Pengambilan'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          ShCard(
            child: Column(
              children: [
                requestBadge(r.status),
                const SizedBox(height: 12),
                Container(
                  width: 148,
                  height: 148,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.cream50,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.forest700, width: 2),
                  ),
                  child: QrImageView(
                    data: 'SHAREASA:${r.id}:${r.pickupCode}',
                    padding: EdgeInsets.zero,
                    eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: AppColors.forest900),
                    dataModuleStyle: const QrDataModuleStyle(
                      dataModuleShape: QrDataModuleShape.square,
                      color: AppColors.forest900,
                    ),
                    semanticsLabel: 'QR pengambilan ${r.pickupCode}',
                  ),
                ),
                const SizedBox(height: 12),
                Text('TUNJUKKAN KODE INI KE KASIR UMKM', style: AppText.micro.muted),
                const SizedBox(height: 4),
                Text(r.pickupCode, style: AppText.display.forest.num.copyWith(letterSpacing: 2.4)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          ShCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Lokasi & Jadwal', style: AppText.cardTitle),
                const SizedBox(height: 8),
                KvRow(label: 'Paket Makanan', value: r.foodName),
                KvRow(label: 'Jumlah', value: '${r.portions} Porsi'),
                KvRow(label: 'Mitra UMKM', value: r.umkmName),
                KvRow(label: 'Alamat', value: r.umkmAddress),
                KvRow(label: 'Slot Waktu', value: r.pickupSlot, last: true),
                const SizedBox(height: 12),
                // Rute dari lokasi penerima saat ini (GPS) ke tempat pengambilan.
                GoogleMapsButton(
                  uri: GoogleMaps.route(destination: '${r.umkmName}, ${r.umkmAddress}'),
                  label: 'Rute Pengambilan (Google Maps)',
                  small: true,
                ),
              ],
            ),
          ),
          if (canConfirm) ...[
            const SizedBox(height: 16),
            ShButton(
              label: 'Konfirmasi Makanan Sudah Diterima',
              icon: Icons.check_circle_outline_rounded,
              block: true,
              onPressed: confirmReceived,
            ),
          ],
          const SizedBox(height: 10),
          ShButton(
            label: 'Chat Mitra UMKM',
            icon: Icons.chat_bubble_outline_rounded,
            variant: ShButtonVariant.secondary,
            block: true,
            onPressed: () => context.push('/chat/${r.id}?channel=umkm_beneficiary'),
          ),
          if (r.hasLinkedDonor) ...[
            const SizedBox(height: 8),
            ShButton(
              label: 'Chat Donatur (${r.donorName})',
              icon: Icons.chat_bubble_outline_rounded,
              variant: ShButtonVariant.outline,
              block: true,
              onPressed: () => context.push('/chat/${r.id}?channel=donor_beneficiary'),
            ),
          ],
        ],
      ),
    );
  }
}

/// PEN-12 — Permintaan & Riwayat (Aktif / Riwayat).
class BeneficiaryHistoryPage extends ConsumerStatefulWidget {
  const BeneficiaryHistoryPage({super.key});

  @override
  ConsumerState<BeneficiaryHistoryPage> createState() => _BeneficiaryHistoryPageState();
}

class _BeneficiaryHistoryPageState extends ConsumerState<BeneficiaryHistoryPage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final mine = myRequests(ref.watch(appStoreProvider), isRemote: ref.watch(syncEnabledProvider));
    final active = mine.where((r) => r.isActive).toList();
    final past = mine.where((r) => !r.isActive).toList();
    final list = _tab == 0 ? active : past;

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Permintaan & Riwayat', back: false),
      body: Column(
        children: [
          ShUnderlineTabs(
            labels: ['Aktif (${active.length})', 'Riwayat (${past.length})'],
            index: _tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
          Expanded(
            child: list.isEmpty
                ? SingleChildScrollView(
                    child: StateBox(
                      icon: Icons.restaurant_rounded,
                      title: _tab == 0 ? 'Belum Ada Permintaan Aktif' : 'Belum Ada Riwayat',
                      message: 'Jelajahi makanan gratis dari mitra UMKM di sekitar Anda.',
                      actionLabel: 'Lihat Katalog Makanan',
                      onAction: () => context.go('/beneficiary/catalog'),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, i) => RequestRow(
                      request: list[i],
                      onTap: () => context.push('/beneficiary/request/${list[i].id}/status'),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
