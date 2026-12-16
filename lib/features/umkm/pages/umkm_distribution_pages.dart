import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/not_found.dart';
import '../../../shared/widgets/payment_proof_picker.dart';
import '../../../shared/widgets/status.dart';
import '../../../shared/widgets/transaction_feedback.dart';
import '../../donor/widgets/delivery_proof.dart';
import '../widgets/proof_photo_picker.dart';

Widget _groupLabel(String text) => Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: Text(text, style: AppText.caption.w700),
    );

/// UMKM-07 — Manajemen Distribusi (tab Aktif / Selesai).
class UmkmDistributionsPage extends ConsumerStatefulWidget {
  const UmkmDistributionsPage({super.key});

  @override
  ConsumerState<UmkmDistributionsPage> createState() => _UmkmDistributionsPageState();
}

class _UmkmDistributionsPageState extends ConsumerState<UmkmDistributionsPage> {
  int _tab = 0;
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Cocokkan kata kunci ke kode pesanan, makanan, nama donatur/penerima, resi, atau alamat.
  bool _matches(List<String> fields) {
    final q = _query.trim().toLowerCase();
    return q.isEmpty || fields.any((f) => f.toLowerCase().contains(q));
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appStoreProvider);
    final myId = data.myUmkmId;
    final dons = data.donations
        .where((d) => d.umkmId == myId)
        .where((d) => _matches([d.id, d.foodName, d.donorName, d.trackingNumber, d.deliveryAddress]))
        .toList();
    final pendingAcc = data.pendingPaymentAccFor(myId)
        .where((d) => _matches([d.id, d.foodName, d.donorName, d.trackingNumber, d.deliveryAddress]))
        .toList();
    final pendingAccIds = {for (final d in pendingAcc) d.id};
    final reqs = data.requests
        .where((r) => r.umkmId == myId && r.status != RequestStatus.submitted && r.status != RequestStatus.rejected)
        .where((r) => _matches([r.id, r.foodName, r.beneficiaryName, r.pickupCode]))
        .toList();
    final activeDons = dons.where((d) => d.isActive && !pendingAccIds.contains(d.id)).toList();
    final activeReqs = reqs.where((r) => r.status != RequestStatus.received).toList();
    final doneDons = dons.where((d) => d.status == DonationStatus.completed).toList();
    final doneReqs = reqs.where((r) => r.status == RequestStatus.received).toList();
    final showDons = _tab == 0 ? activeDons : doneDons;
    final showReqs = _tab == 0 ? activeReqs : doneReqs;

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: ShTopBar(
        title: 'Manajemen Distribusi',
        back: false,
        actions: [
          ShButton(
            label: 'Riwayat',
            variant: ShButtonVariant.secondary,
            small: true,
            onPressed: () => context.push('/umkm/history'),
          ),
        ],
      ),
      body: Column(
        children: [
          ShUnderlineTabs(
            labels: [
              'Aktif (${pendingAcc.length + activeDons.length + activeReqs.length})',
              'Selesai (${doneDons.length + doneReqs.length})',
            ],
            index: _tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: ShSearchBar(
              key: const ValueKey('umkm-distribution-search'),
              controller: _search,
              hint: 'Cari kode pesanan, makanan, donatur, atau resi...',
              onChanged: (v) => setState(() => _query = v),
              onClear: () {
                _search.clear();
                setState(() => _query = '');
              },
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                if (pendingAcc.isEmpty && showDons.isEmpty && showReqs.isEmpty && _query.trim().isNotEmpty)
                  StateBox(
                    icon: Icons.search_off_rounded,
                    title: 'Tidak Ditemukan',
                    message: 'Tidak ada pesanan yang cocok dengan "${_query.trim()}".',
                  )
                else if ((_tab == 0 && pendingAcc.isEmpty && showDons.isEmpty && showReqs.isEmpty) ||
                    (_tab != 0 && showDons.isEmpty && showReqs.isEmpty))
                  _tab == 0
                      ? const StateBox(
                          icon: Icons.local_shipping_outlined,
                          title: 'Tidak Ada Distribusi Aktif',
                          message: 'Semua paket makanan yang disetujui telah selesai disalurkan.',
                        )
                      : const StateBox(
                          icon: Icons.check_circle_outline_rounded,
                          title: 'Belum Ada yang Selesai',
                          message: 'Distribusi selesai akan tampil di sini.',
                        ),
                if (_tab == 0 && pendingAcc.isNotEmpty) ...[
                  _groupLabel('PERLU ACC PEMBAYARAN (${pendingAcc.length})'),
                  for (final d in pendingAcc) ...[
                    ShCard(
                      padding: const EdgeInsets.all(14),
                      onTap: () => context.push('/umkm/distributions/${d.id}/status'),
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
                              const StatusBadge('Menunggu ACC Anda', tone: BadgeTone.warning),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text('${d.foodName} (${d.portions} porsi)', style: AppText.bodySm.w700),
                          const SizedBox(height: 2),
                          Text(
                            'Total ${formatRupiah(d.totalAmount)} · Bagian toko ${formatRupiah(d.vendorShareAmount ?? data.splitOf(d).vendorShare)}',
                            style: AppText.caption,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Admin: ${d.adminPaymentApproval.label} · Ketuk untuk lihat bukti & ACC →',
                            style: AppText.micro.forest,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  const SizedBox(height: 6),
                ],
                if (showDons.isNotEmpty && _tab == 0) _groupLabel('PESANAN SPONSOR DONATUR'),
                for (final d in showDons) ...[
                  DonationRow(
                    donation: d,
                    showDonor: true,
                    onTap: () => context.push('/umkm/distributions/${d.id}/status'),
                  ),
                  const SizedBox(height: 12),
                ],
                if (showReqs.isNotEmpty && _tab == 0) _groupLabel('PENGAMBILAN PENERIMA'),
                for (final r in showReqs) ...[
                  RequestRow(
                    request: r,
                    showBeneficiary: true,
                    onTap: () => context.push('/umkm/distributions/${r.id}/status'),
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// UMKM-08 — Permintaan Masuk (Menunggu / Diproses / Selesai).
class UmkmRequestsPage extends ConsumerStatefulWidget {
  const UmkmRequestsPage({super.key});

  @override
  ConsumerState<UmkmRequestsPage> createState() => _UmkmRequestsPageState();
}

class _UmkmRequestsPageState extends ConsumerState<UmkmRequestsPage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appStoreProvider);
    final all = data.requests.where((r) => r.umkmId == data.myUmkmId).toList();
    final waiting = all.where((r) => r.status == RequestStatus.submitted).toList();
    final list = switch (_tab) {
      0 => waiting,
      1 => all.where((r) => r.status == RequestStatus.approved || r.status == RequestStatus.ready).toList(),
      _ => all.where((r) => r.status == RequestStatus.received || r.status == RequestStatus.rejected).toList(),
    };

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Permintaan Masuk', back: false),
      body: Column(
        children: [
          ShUnderlineTabs(
            labels: ['Menunggu (${waiting.length})', 'Diproses', 'Selesai'],
            index: _tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
          Expanded(
            child: list.isEmpty
                ? const SingleChildScrollView(
                    child: StateBox(
                      icon: Icons.inbox_outlined,
                      title: 'Tidak Ada Permintaan',
                      message: 'Permintaan makanan dari penerima manfaat akan tampil di sini.',
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, i) => RequestRow(
                      request: list[i],
                      showBeneficiary: true,
                      onTap: () => context.push('/umkm/requests/${list[i].id}'),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// UMKM-09 — Detail Permintaan (Setujui / Tolak dengan alasan).
class UmkmRequestDetailPage extends ConsumerWidget {
  const UmkmRequestDetailPage({super.key, required this.requestId});
  final String requestId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(appStoreProvider.select((s) => s.requestById(requestId)));
    if (r == null) {
      return const NotFoundScaffold(
        title: 'Detail Permintaan',
        heading: 'Permintaan Tidak Ditemukan',
        message: 'Data tidak tersedia.',
        icon: Icons.inbox_outlined,
      );
    }
    final store = ref.read(appStoreProvider.notifier);

    Future<void> reject() async {
      final reason = await showShModal<String>(
        context,
        title: 'Tolak Permintaan',
        body: const _RejectReasonForm(),
      );
      if (reason == null || !context.mounted) return;
      store.rejectRequest(r.id, reason.isEmpty ? 'Stok harian telah habis.' : reason);
      showShToast(context, 'Permintaan telah ditolak.');
    }

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Detail Permintaan'),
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
                const Divider(height: 24),
                KvRow(label: 'Penerima', value: r.beneficiaryName),
                KvRow(label: 'Jumlah Porsi', value: '${r.portions} Porsi'),
                KvRow(label: 'Slot Pengambilan', value: r.pickupSlot),
                KvRow(label: 'Kode Ambil', value: r.pickupCode, valueStyle: AppText.bodySm.w700.forest.num, last: true),
                if (r.note.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  ShCard(
                    soft: true,
                    padding: const EdgeInsets.all(12),
                    child: SizedBox(
                      width: double.infinity,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Catatan Penerima', style: AppText.micro.muted),
                          const SizedBox(height: 4),
                          Text(r.note, style: AppText.caption),
                        ],
                      ),
                    ),
                  ),
                ],
                if (r.rejectionReason.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  ShCard(
                    color: AppColors.errorBg,
                    padding: const EdgeInsets.all(12),
                    child: SizedBox(
                      width: double.infinity,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Alasan Penolakan', style: AppText.micro.error),
                          const SizedBox(height: 4),
                          Text(r.rejectionReason, style: AppText.caption),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          ShButton(
            label: 'Chat Penerima (${r.beneficiaryName})',
            icon: Icons.chat_bubble_outline_rounded,
            variant: ShButtonVariant.secondary,
            block: true,
            onPressed: () => context.push('/chat/${r.id}?channel=umkm_beneficiary'),
          ),
          const SizedBox(height: 12),
          if (r.status == RequestStatus.submitted)
            Row(
              children: [
                Expanded(
                  child: ShButton(label: 'Tolak', variant: ShButtonVariant.danger, block: true, onPressed: reject),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ShButton(
                    label: 'Setujui Permintaan',
                    block: true,
                    onPressed: () {
                      store.approveRequest(r.id);
                      showShToast(context, 'Permintaan disetujui! Lanjut kelola status.', ToastType.success);
                      context.push('/umkm/distributions/${r.id}/status');
                    },
                  ),
                ),
              ],
            )
          else if (r.status != RequestStatus.rejected)
            ShButton(
              label: 'Kelola Status Penyaluran',
              block: true,
              onPressed: () => context.push('/umkm/distributions/${r.id}/status'),
            ),
          if (r.status != RequestStatus.submitted) ...[
            const SizedBox(height: 16),
            TransactionFeedbackCard(txId: r.id, viewer: AppRole.umkm),
          ],
        ],
      ),
    );
  }
}

/// Isi dialog tolak — memiliki controller sendiri agar aman saat dialog beranimasi tutup.
class _RejectReasonForm extends StatefulWidget {
  const _RejectReasonForm();

  @override
  State<_RejectReasonForm> createState() => _RejectReasonFormState();
}

class _RejectReasonFormState extends State<_RejectReasonForm> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Berikan alasan singkat penolakan untuk penerima manfaat.', style: AppText.caption),
        const SizedBox(height: 12),
        ShTextField(
          label: 'Alasan Penolakan',
          controller: _reason,
          hint: 'Contoh: Stok porsi harian sudah habis.',
          maxLines: 3,
          minLines: 3,
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: ShButton(
                label: 'Batal',
                variant: ShButtonVariant.ghost,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ShButton(
                label: 'Tolak Permintaan',
                variant: ShButtonVariant.danger,
                onPressed: () => Navigator.of(context).pop(_reason.text.trim()),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// UMKM-10 — Kelola Status Distribusi (donasi DON-/FID- atau permintaan REQ-).
class UmkmStatusPage extends ConsumerWidget {
  const UmkmStatusPage({super.key, required this.itemId});
  final String itemId;

  static const _donationSteps = [
    (DonationStatus.pending, 'Donasi Masuk'),
    (DonationStatus.accepted, 'Diterima UMKM'),
    (DonationStatus.preparing, 'Sedang Disiapkan'),
    (DonationStatus.ready, 'Siap Disalurkan'),
    (DonationStatus.completed, 'Selesai Tersalurkan'),
  ];

  static const _requestSteps = [
    (RequestStatus.submitted, 'Diajukan'),
    (RequestStatus.approved, 'Disetujui UMKM'),
    (RequestStatus.ready, 'Siap Diambil'),
    (RequestStatus.received, 'Sudah Diambil Penerima'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final donation = ref.watch(appStoreProvider.select((s) => s.donationById(itemId)));
    final request = ref.watch(appStoreProvider.select((s) => s.requestById(itemId)));
    if (donation == null && request == null) {
      return const NotFoundScaffold(
        title: 'Kelola Status',
        heading: 'Data Tidak Ditemukan',
        message: 'Transaksi tidak tersedia.',
      );
    }
    final store = ref.read(appStoreProvider.notifier);
    final isDon = donation != null;
    final labels = isDon ? [for (final s in _donationSteps) s.$2] : [for (final s in _requestSteps) s.$2];
    final current = isDon
        ? _donationSteps.indexWhere((s) => s.$1 == donation.status)
        : _requestSteps.indexWhere((s) => s.$1 == request!.status);

    void setStep(int i) {
      if (isDon) {
        final next = _donationSteps[i].$1;
        if (next == DonationStatus.completed && donation.proof == null) {
          _uploadProof(context, ref, donation);
          return;
        }
        store.setDonationStatus(donation.id, next);
      } else {
        if (request!.status == RequestStatus.rejected) return;
        store.setRequestStatus(request.id, _requestSteps[i].$1);
      }
      showShToast(context, 'Status distribusi & lokasi live diperbarui!', ToastType.success);
    }

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: ShTopBar(
        title: 'Kelola Status Distribusi',
        actions: [
          ShIconButton(
            icon: Icons.chat_bubble_outline_rounded,
            style: ShIconButtonStyle.soft,
            iconSize: 18,
            tooltip: isDon ? 'Chat Donatur' : 'Chat Penerima',
            onTap: () => context.push(
              isDon ? '/chat/${donation.id}?channel=donor_umkm' : '/chat/${request!.id}?channel=umkm_beneficiary',
            ),
          ),
        ],
      ),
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
                          isDon ? (donation.isFidyah ? 'Amanah Fidyah' : 'Sponsor Donatur') : 'Pengambilan Penerima',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (isDon) donationBadge(donation.status) else requestBadge(request!.status),
                  ],
                ),
                const SizedBox(height: 8),
                Text(isDon ? donation.foodName : request!.foodName, style: AppText.title),
                const SizedBox(height: 4),
                Text(
                  isDon
                      ? 'Donatur: ${donation.donorName} · ${donation.portions} porsi'
                      : 'Penerima: ${request!.beneficiaryName} · ${request.portions} porsi',
                  style: AppText.caption,
                ),
                const SizedBox(height: 12),
                if (!isDon) ...[
                  ShCard(
                    soft: true,
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Expanded(child: Text('Kode Verifikasi Ambil', style: AppText.caption)),
                        Text(request!.pickupCode, style: AppText.section.forest.num),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  ShButton(
                    label: 'Chat Penerima',
                    icon: Icons.chat_bubble_outline_rounded,
                    variant: ShButtonVariant.secondary,
                    small: true,
                    block: true,
                    onPressed: () => context.push('/chat/${request.id}?channel=umkm_beneficiary'),
                  ),
                ]
                else ...[
                  Row(
                    children: [
                      Expanded(
                        child: ShButton(
                          label: 'Chat Donatur',
                          icon: Icons.chat_bubble_outline_rounded,
                          variant: ShButtonVariant.secondary,
                          small: true,
                          block: true,
                          onPressed: () => context.push('/chat/${donation.id}?channel=donor_umkm'),
                        ),
                      ),
                      if (donation.proof != null) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: ShButton(
                            label: 'Lihat Bukti',
                            icon: Icons.photo_camera_outlined,
                            variant: ShButtonVariant.outline,
                            small: true,
                            block: true,
                            onPressed: () => context.push('/donor/donation/${donation.id}/proof'),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (donation.hasBeneficiary) ...[
                    const SizedBox(height: 8),
                    ShButton(
                      label: 'Chat Penerima (${donation.beneficiaryName})',
                      icon: Icons.chat_bubble_outline_rounded,
                      variant: ShButtonVariant.outline,
                      small: true,
                      block: true,
                      onPressed: () => context.push('/chat/${donation.id}?channel=umkm_beneficiary'),
                    ),
                  ],
                ],
              ],
            ),
          ),
          if (isDon && donation.umkmId == ref.watch(appStoreProvider.select((s) => s.myUmkmId))) ...[
            const SizedBox(height: 16),
            _UmkmPaymentCheckCard(donation: donation),
          ],
          const SizedBox(height: 16),
          ShCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Perbarui Tahap & Lokasi Live', style: AppText.cardTitle),
                const SizedBox(height: 12),
                for (var i = 0; i < labels.length; i++) ...[
                  _StepOption(
                    index: i,
                    label: labels[i],
                    done: i <= current,
                    isCurrent: i == current,
                    onTap: () => setStep(i),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          TransactionFeedbackCard(txId: itemId, viewer: AppRole.umkm),
          if (isDon) ...[
            const SizedBox(height: 16),
            ShCard(
              soft: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.photo_camera_outlined, size: 18, color: AppColors.forest700),
                      const SizedBox(width: 8),
                      Expanded(child: Text('Bukti Selesai Penyerahan', style: AppText.cardTitle)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Unggah foto penyerahan & nama penerima agar Donatur melihat bukti resmi.',
                    style: AppText.caption,
                  ),
                  const SizedBox(height: 12),
                  ShButton(
                    label: donation.proof != null ? 'Perbarui Foto Bukti Penyerahan' : 'Unggah Bukti & Tandai Selesai',
                    block: true,
                    onPressed: () => _uploadProof(context, ref, donation),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _uploadProof(BuildContext context, WidgetRef ref, Donation d) async {
    final saved = await showShSheet<bool>(
      context,
      title: 'Unggah Bukti Penyerahan',
      builder: (ctx) => _ProofForm(donation: d),
    );
    if (saved == true && context.mounted) {
      showShToast(context, 'Bukti penyerahan tersimpan! Transaksi selesai.', ToastType.success);
    }
  }
}

class _StepOption extends StatelessWidget {
  const _StepOption({
    required this.index,
    required this.label,
    required this.done,
    required this.isCurrent,
    required this.onTap,
  });

  final int index;
  final String label;
  final bool done;
  final bool isCurrent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: done ? AppColors.sage50 : AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: done ? AppColors.forest700 : AppColors.border, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: done ? AppColors.forest700 : AppColors.sage100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: done
                    ? const Icon(Icons.check_rounded, size: 15, color: AppColors.white)
                    : Text('${index + 1}', style: AppText.caption.w700.forest),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(label, style: AppText.bodySm.w700)),
              if (isCurrent) const StatusBadge('Saat Ini'),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProofForm extends ConsumerStatefulWidget {
  const _ProofForm({required this.donation});
  final Donation donation;

  @override
  ConsumerState<_ProofForm> createState() => _ProofFormState();
}

class _ProofFormState extends ConsumerState<_ProofForm> {
  final _formKey = GlobalKey<FormState>();
  late List<String> _photos;
  String? _photoError;
  late final TextEditingController _by, _loc, _note;

  String get _samplePhoto => widget.donation.isFidyah
      ? 'assets/images/food/proof_fidyah.svg'
      : 'assets/images/food/proof_handover.svg';

  @override
  void initState() {
    super.initState();
    final d = widget.donation;
    final p = d.proof;
    _photos = p?.allPhotos ?? [];
    _by = TextEditingController(text: p?.receivedBy ?? (d.hasBeneficiary ? d.beneficiaryName : ''));
    _loc = TextEditingController(text: p?.location ?? d.liveTracking?.destinationLabel ?? '')
      ..addListener(() => setState(() {}));
    _note = TextEditingController(
      text: p?.note ?? 'Alhamdulillah ${d.portions} porsi ${d.foodName} telah diserahkan dan diterima dengan baik.',
    );
  }

  @override
  void dispose() {
    _by.dispose();
    _loc.dispose();
    _note.dispose();
    super.dispose();
  }

  DonationProof _draftProof() => DonationProof(
        photo: _photos.first,
        photos: List.of(_photos),
        receivedBy: _by.text.trim().isEmpty ? 'Penerima Manfaat' : _by.text.trim(),
        deliveredAt: 'Baru saja',
        location: _loc.text.trim().isEmpty ? (widget.donation.liveTracking?.destinationLabel ?? '-') : _loc.text.trim(),
        note: _note.text.trim(),
        verifiedCode: 'VER-${widget.donation.id.substring(widget.donation.id.length - 3)}',
      );

  /// Pratinjau tampilan "Bukti Pengiriman" seperti yang akan dilihat donatur.
  void _previewForDonor() {
    if (_photos.isEmpty) {
      setState(() => _photoError = 'Tambahkan foto dulu untuk melihat pratinjau.');
      return;
    }
    showDeliveryProofViewer(
      context,
      widget.donation.copyWith(status: DonationStatus.completed, proof: _draftProof()),
    );
  }

  void _save() {
    final formOk = _formKey.currentState!.validate();
    if (_photos.isEmpty) {
      setState(() => _photoError = 'Foto bukti pengiriman wajib diunggah (kamera atau galeri).');
      showShToast(context, 'Tambahkan foto bukti pengiriman terlebih dahulu.', ToastType.error);
      return;
    }
    if (!formOk) return;
    ref.read(appStoreProvider.notifier).completeDonationWithProof(
          widget.donation.id,
          photo: _photos.first,
          photos: List.of(_photos),
          receivedBy: _by.text.trim(),
          location: _loc.text.trim(),
          note: _note.text.trim().isEmpty ? 'Penyaluran selesai dengan baik.' : _note.text.trim(),
        );
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.infoBg,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline_rounded, size: 18, color: AppColors.info),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Unggah satu atau beberapa foto dokumentasi (kemasan, pengiriman, & saat diterima). '
                    'Semua foto tampil sebagai "Bukti Pengiriman" di halaman Live Tracking donatur.',
                    style: AppText.caption.withColor(AppColors.textPrimary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ProofPhotoPicker(
            photos: _photos,
            samplePhoto: _samplePhoto,
            location: _loc.text.trim(),
            donationId: widget.donation.id,
            errorText: _photoError,
            onChanged: (photos, _) => setState(() {
              _photos = photos;
              if (photos.isNotEmpty) _photoError = null;
            }),
          ),
          const SizedBox(height: 16),
          ShTextField(
            label: 'Nama Penerima / Koordinator',
            controller: _by,
            hint: 'Contoh: Koordinator Posko Rungkut (Bpk. Darto)',
            required: true,
            validator: Validators.required(),
          ),
          const SizedBox(height: 12),
          ShTextField(
            label: 'Lokasi Penyerahan',
            controller: _loc,
            hint: 'Contoh: Posko Berbagi Rungkut, Surabaya',
            required: true,
            validator: Validators.required(),
          ),
          const SizedBox(height: 12),
          ShTextField(label: 'Catatan Dokumentasi', controller: _note, maxLines: 3, minLines: 3),
          const SizedBox(height: 20),
          ShButton(
            label: 'Pratinjau Tampilan Donatur',
            icon: Icons.visibility_outlined,
            variant: ShButtonVariant.outline,
            block: true,
            onPressed: _previewForDonor,
          ),
          const SizedBox(height: 10),
          ShButton(label: 'Simpan & Selesaikan', icon: Icons.check_circle_outline_rounded, block: true, onPressed: _save),
        ],
      ),
    );
  }
}

/// UMKM-11 — Riwayat Donasi UMKM.
class UmkmHistoryPage extends ConsumerWidget {
  const UmkmHistoryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appStoreProvider);
    final myId = data.myUmkmId;
    final dons = data.donations.where((d) => d.umkmId == myId).toList();
    final reqs = data.requests
        .where((r) => r.umkmId == myId && (r.status == RequestStatus.received || r.status == RequestStatus.rejected))
        .toList();

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Riwayat Donasi UMKM'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          _groupLabel('DONASI TERCATAT (${dons.length})'),
          for (final d in dons) ...[
            DonationRow(
              donation: d,
              showDonor: true,
              onTap: () => context.push('/umkm/distributions/${d.id}/status'),
            ),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 8),
          _groupLabel('PENGAMBILAN SELESAI (${reqs.length})'),
          if (reqs.isEmpty)
            const StateBox(
              icon: Icons.schedule_rounded,
              title: 'Belum Ada Riwayat Pengambilan',
              message: 'Riwayat pengambilan penerima manfaat akan tampil di sini.',
            ),
          for (final r in reqs) ...[
            RequestRow(
              request: r,
              showBeneficiary: true,
              onTap: () => context.push('/umkm/requests/${r.id}'),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

/// Warung makan ikut memverifikasi apakah dana donatur sudah benar-benar masuk
/// (selain Admin). Hanya muncul untuk pesanan milik toko sendiri.
class _UmkmPaymentCheckCard extends ConsumerWidget {
  const _UmkmPaymentCheckCard({required this.donation});
  final Donation donation;

  Future<void> _reject(BuildContext context, WidgetRef ref) async {
    final reasonCtrl = TextEditingController(text: 'Dana belum masuk ke rekening / QRIS warung.');
    final reason = await showShModal<String>(
      context,
      title: 'Dana Belum Masuk?',
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Donatur akan diminta mengecek & mengunggah ulang bukti pembayaran.',
            style: AppText.caption,
          ),
          const SizedBox(height: 12),
          ShTextField(label: 'Alasan', controller: reasonCtrl, maxLines: 3, minLines: 2),
        ],
      ),
      actionsBuilder: (ctx) => [
        Expanded(
          child: ShButton(
            label: 'Batal',
            variant: ShButtonVariant.ghost,
            onPressed: () => Navigator.of(ctx).pop(),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ShButton(
            label: 'Tandai Belum Masuk',
            variant: ShButtonVariant.danger,
            onPressed: () => Navigator.of(ctx).pop(reasonCtrl.text.trim()),
          ),
        ),
      ],
    );
    reasonCtrl.dispose();
    if (reason == null || !context.mounted) return;
    final ok = ref.read(appStoreProvider.notifier).umkmConfirmPayment(donation.id, approved: false, reason: reason);
    showShToast(
      context,
      ok ? 'Ditandai dana belum masuk · donatur diberitahu.' : 'Pesanan ini bukan milik toko Anda.',
      ok ? ToastType.warning : ToastType.error,
    );
  }

  Future<void> _approve(BuildContext context, WidgetRef ref) async {
    final yes = await showShConfirm(
      context,
      title: 'ACC Bukti Pembayaran?',
      message: 'Pastikan nominal ${formatRupiah(donation.totalAmount)} sudah sesuai dengan bukti transfer '
          'sebelum mengonfirmasi.',
      confirmLabel: 'Ya, ACC Pembayaran',
    );
    if (!yes || !context.mounted) return;
    final wasAdminApproved = donation.adminPaymentApproval == PaymentPartyApproval.approved;
    final ok = ref.read(appStoreProvider.notifier).umkmConfirmPayment(donation.id, approved: true);
    showShToast(
      context,
      !ok
          ? 'Pesanan ini bukan milik toko Anda.'
          : (wasAdminApproved
              ? 'Pembayaran ${donation.id} Lunas! Disetujui Admin & UMKM, saldo masuk dompet.'
              : 'ACC UMKM tersimpan! Menunggu ACC Admin agar status Lunas & masuk saldo.'),
      ok ? ToastType.success : ToastType.error,
    );
  }

  static BadgeTone _partyTone(PaymentPartyApproval p) => switch (p) {
        PaymentPartyApproval.approved => BadgeTone.success,
        PaymentPartyApproval.rejected => BadgeTone.error,
        PaymentPartyApproval.pending => BadgeTone.warning,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appStoreProvider);
    final status = donation.paymentConfirmationStatus;
    final canDecide = donation.needsUmkmPaymentAcc;
    final vendorShare = donation.vendorShareAmount ?? data.splitOf(donation).vendorShare;
    final umkmApprovedWaitingAdmin =
        donation.umkmPaymentApproval == PaymentPartyApproval.approved &&
        donation.adminPaymentApproval != PaymentPartyApproval.approved &&
        !donation.isFullyPaymentConfirmed;

    return ShCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('Cek Dana Masuk', style: AppText.cardTitle)),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: StatusBadge(status.label, tone: paymentBadgeTone(status)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          KvRow(label: 'Total Dibayar Donatur', value: formatRupiah(donation.totalAmount)),
          KvRow(
            label: 'Bagian Masuk Dompet',
            value: formatRupiah(vendorShare),
            valueStyle: AppText.label.forest,
          ),
          const Divider(height: 16),
          Row(
            children: [
              Expanded(child: Text('Admin Shareasa', style: AppText.caption)),
              StatusBadge(
                donation.adminPaymentApproval.label,
                tone: _partyTone(donation.adminPaymentApproval),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(child: Text('Pemilik UMKM (Anda)', style: AppText.caption.w700)),
              StatusBadge(
                donation.umkmPaymentApproval.label,
                tone: _partyTone(donation.umkmPaymentApproval),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (donation.isFullyPaymentConfirmed)
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.successBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.account_balance_wallet_outlined, size: 18, color: AppColors.success),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Lunas · Disetujui Admin & UMKM. Dana bagian warung sudah masuk ke Saldo Rekening Shareasa Anda.',
                      style: AppText.caption.withColor(AppColors.success),
                    ),
                  ),
                  TextButton(
                    onPressed: () => context.push('/umkm/wallet'),
                    child: const Text('Lihat Dompet'),
                  ),
                ],
              ),
            )
          else if (umkmApprovedWaitingAdmin)
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.infoBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Anda sudah ACC pembayaran ini. Menunggu ACC Admin Shareasa agar status menjadi Lunas & dana masuk ke Saldo Dompet Anda.',
                style: AppText.caption,
              ),
            )
          else
            Text(
              canDecide
                  ? 'Anda dapat langsung ACC atau menolak bukti bayar ini tanpa menunggu Admin. Pembayaran Lunas setelah Admin & UMKM sama-sama ACC.'
                  : 'Donatur belum mengunggah bukti pembayaran.',
              style: AppText.caption,
            ),
          if (donation.hasPaymentProof) ...[
            const SizedBox(height: 10),
            ShButton(
              label: 'Lihat Bukti Pembayaran',
              icon: Icons.receipt_long_outlined,
              variant: ShButtonVariant.outline,
              small: true,
              block: true,
              onPressed: () => showPaymentProofPreview(context, donation),
            ),
          ],
          if (canDecide) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: ShButton(
                    label: 'Belum Masuk',
                    variant: ShButtonVariant.danger,
                    small: true,
                    block: true,
                    onPressed: () => _reject(context, ref),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ShButton(
                    label: 'ACC Pembayaran',
                    icon: Icons.verified_rounded,
                    small: true,
                    block: true,
                    onPressed: () => _approve(context, ref),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
