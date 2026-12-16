import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/data/surabaya_directory.dart';
import '../../../shared/data/sync_service.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/not_found.dart';
import '../../../shared/widgets/payment_proof_picker.dart';
import '../../../shared/widgets/payment_simulation.dart';
import '../../directory/pages/directory_pages.dart';
import '../../donation/pages/donation_confirm_page.dart';

class FidyahTier {
  const FidyahTier(this.rate, this.title, this.desc);
  final int rate;
  final String title;
  final String desc;
}

/// Tarif dari prototipe. **Belum diverifikasi** terhadap ketetapan lembaga zakat —
/// lihat keputusan bisnis di README sebelum dipakai untuk transaksi nyata.
const fidyahTiers = [
  FidyahTier(45000, 'Paket Hemat', 'Setara 2–3 porsi makan sederhana/hari'),
  FidyahTier(60000, 'Standar (Rekomendasi)', 'Setara 3 porsi makan bergizi/hari'),
  FidyahTier(75000, 'Paket Istimewa', 'Setara paket makan lengkap + buah/hari'),
];

const fidyahPaymentMethods = ['QRIS'];

const _rateNotice =
    'Tarif fidyah per hari di aplikasi ini masih menunggu verifikasi tim Shareasa. Untuk kepastian besaran, rujuk ketetapan lembaga zakat di daerah Anda.';

/// DON-12 — Tentang Fidyah (tab Fidyah).
class FidyahInfoPage extends StatelessWidget {
  const FidyahInfoPage({super.key});

  @override
  Widget build(BuildContext context) {
    const steps = [
      TimelineEntry(
        title: 'Hitung di Kalkulator',
        description: 'Masukkan jumlah hari puasa yang ditinggalkan.',
        state: TimelineState.done,
      ),
      TimelineEntry(
        title: 'Dimasak Mitra UMKM',
        description: 'Dana dialokasikan ke UMKM kuliner terverifikasi.',
        state: TimelineState.done,
      ),
      TimelineEntry(
        title: 'Diterima Mustahik & Dilaporkan',
        description: 'Anda menerima bukti transaksi dan status penyaluran.',
        state: TimelineState.done,
      ),
    ];
    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Tentang Fidyah', back: false, dark: true),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          HeroForest(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const StatusBadge('Amanah & Transparan', tone: BadgeTone.white),
                const SizedBox(height: 12),
                Text('Tunaikan Fidyah, Hadirkan Makanan Bergizi', style: AppText.display.white),
                const SizedBox(height: 8),
                Text(
                  'Dana Fidyah Anda dikonversi menjadi paket makanan siap santap oleh UMKM lokal dan disalurkan kepada fakir miskin.',
                  style: AppText.bodySm.copyWith(color: const Color(0xD6FFFFFF)),
                ),
                const SizedBox(height: 16),
                ShButton(
                  label: 'Buka Kalkulator Fidyah',
                  icon: Icons.calculate_outlined,
                  variant: ShButtonVariant.accent,
                  block: true,
                  onPressed: () => context.push('/donor/fidyah/calculator'),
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
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Siapa yang Wajib Membayar Fidyah?', style: AppText.cardTitle),
                      const SizedBox(height: 8),
                      for (final t in const [
                        'Lansia yang tidak lagi mampu menjalankan ibadah puasa.',
                        'Penderita sakit menahun yang kecil harapan sembuhnya.',
                        'Ibu hamil atau menyusui yang khawatir akan kondisi diri/bayinya (sesuai ketentuan fikih).',
                      ])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text('•  $t', style: AppText.bodySm.secondary),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                ShCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Alur Penyaluran Fidyah di Shareasa', style: AppText.cardTitle),
                      const SizedBox(height: 12),
                      const ShTimeline(entries: steps),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const SimulationNotice(message: _rateNotice),
                const SizedBox(height: 12),
                ShButton(
                  label: 'Mulai Hitung & Bayar Fidyah',
                  block: true,
                  onPressed: () => context.push('/donor/fidyah/calculator'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// DON-13 — Kalkulator Fidyah (hari × orang × tarif).
class FidyahCalculatorPage extends ConsumerWidget {
  const FidyahCalculatorPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = ref.watch(appStoreProvider.select((s) => s.fidyahDraft));
    final store = ref.read(appStoreProvider.notifier);
    final total = AppStore.fidyahTotal(f);
    final portions = AppStore.fidyahPortions(total);

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Kalkulator Fidyah'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              gradient: AppColors.impactGradient,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              boxShadow: AppShadows.sm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('ESTIMASI KEWAJIBAN FIDYAH', style: AppText.micro.copyWith(color: const Color(0xD1FFFFFF))),
                const SizedBox(height: 4),
                Text(formatRupiah(total), style: AppText.display.white.num),
                const SizedBox(height: 4),
                Text.rich(
                  TextSpan(
                    style: AppText.caption.copyWith(color: const Color(0xE0FFFFFF)),
                    children: [
                      TextSpan(text: '${f.days} hari × ${f.people} orang · Setara '),
                      TextSpan(text: '±$portions porsi', style: AppText.caption.w700.white),
                      const TextSpan(text: ' makanan bergizi'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          ShCard(
            child: Column(
              children: [
                _StepperRow(
                  title: 'Jumlah Hari Puasa Ditinggalkan',
                  subtitle: 'Maksimal 365 hari per transaksi',
                  value: f.days,
                  max: 365,
                  onChanged: (v) => store.updateFidyahDraft((d) => d.copyWith(days: v)),
                ),
                const Divider(height: 32),
                _StepperRow(
                  title: 'Jumlah Orang',
                  subtitle: 'Bisa menunaikan untuk anggota keluarga',
                  value: f.people,
                  max: 20,
                  onChanged: (v) => store.updateFidyahDraft((d) => d.copyWith(people: v)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text('Pilih Standar Nilai Fidyah / Hari', style: AppText.cardTitle),
          const SizedBox(height: 8),
          for (final t in fidyahTiers) ...[
            OptionCard(
              selected: f.ratePerDay == t.rate,
              title: t.title,
              subtitle: t.desc,
              trailing: Text(formatRupiah(t.rate), style: AppText.bodySm.w700.forest.num),
              onTap: () => store.updateFidyahDraft((d) => d.copyWith(ratePerDay: t.rate)),
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 4),
          const SimulationNotice(message: _rateNotice),
        ],
      ),
      bottomNavigationBar: StickyFooter(
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Total Fidyah', style: AppText.caption),
                  Text(formatRupiah(total), style: AppText.cardTitle.forest.num),
                ],
              ),
            ),
            ShButton(label: 'Lanjut Pembayaran', onPressed: () => context.push('/donor/fidyah/pay')),
          ],
        ),
      ),
    );
  }
}

class _StepperRow extends StatelessWidget {
  const _StepperRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.max,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final int value;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppText.bodySm.w700),
              Text(subtitle, style: AppText.caption),
            ],
          ),
        ),
        const SizedBox(width: 8),
        ShStepper(value: value, min: 1, max: max, onChanged: onChanged),
      ],
    );
  }
}

/// DON-14 — Formulir Pembayaran Fidyah.
class FidyahPayPage extends ConsumerStatefulWidget {
  const FidyahPayPage({super.key});

  @override
  ConsumerState<FidyahPayPage> createState() => _FidyahPayPageState();
}

class _FidyahPayPageState extends ConsumerState<FidyahPayPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name, _niat;

  @override
  void initState() {
    super.initState();
    final data = ref.read(appStoreProvider);
    final f = data.fidyahDraft;
    final donor = data.profileOf(AppRole.donor);
    _name = TextEditingController(text: f.donorName.isEmpty ? donor.name : f.donorName);
    _niat = TextEditingController(text: f.niat);
  }

  @override
  void dispose() {
    _name.dispose();
    _niat.dispose();
    super.dispose();
  }

  void _submit() {
    final formOk = _formKey.currentState!.validate();
    final f = ref.read(appStoreProvider).fidyahDraft;
    if (f.targetRecipientId.isEmpty) {
      showShToast(context, 'Pilih panti / lembaga penerima fidyah terlebih dahulu.', ToastType.warning);
      return;
    }
    if (!formOk) return;
    ref.read(appStoreProvider.notifier).updateFidyahDraft(
          (d) => d.copyWith(
            donorName: _name.text.trim(),
            donorPhone: '', // nomor HP tidak lagi diminta
            niat: _niat.text.trim(),
            paymentMethod: 'QRIS',
          ),
        );
    context.push('/donor/fidyah/summary');
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appStoreProvider);
    final store = ref.read(appStoreProvider.notifier);
    final f = data.fidyahDraft;
    const gap = SizedBox(height: 12);

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Formulir Pembayaran Fidyah'),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            ShCard(
              soft: true,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Total Fidyah (${f.days} hari × ${f.people} org)', style: AppText.caption),
                        Text(formatRupiah(AppStore.fidyahTotal(f)), style: AppText.section.forest.num),
                      ],
                    ),
                  ),
                  ShButton(
                    label: 'Ubah',
                    variant: ShButtonVariant.secondary,
                    small: true,
                    onPressed: () => context.pop(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            ShTextField(
              label: 'Nama Pembayar Fidyah (Atas Nama)',
              controller: _name,
              required: true,
              validator: Validators.all([Validators.required(), Validators.minLength(3)]),
            ),
            gap,
            // Donatur memilih panti/lembaga tujuan; warung makan penyalur diacak otomatis.
            RecipientTargetField(
              label: 'Berbagi ke Panti / Lembaga Mana?',
              selectedId: f.targetRecipientId,
              onChanged: store.chooseFidyahRecipient,
            ),
            if (f.targetRecipientId.isNotEmpty) ...[
              const SizedBox(height: 8),
              _RandomUmkmCard(umkm: data.umkmById(f.umkmId)),
            ],
            gap,
            ShTextField(
              label: 'Niat Fidyah',
              controller: _niat,
              required: true,
              maxLines: 3,
              minLines: 3,
              validator: Validators.all([Validators.required(), Validators.minLength(10)]),
            ),
            gap,
            const ShFieldLabel('Metode Pembayaran'),
            const SizedBox(height: 8),
            OptionCard(
              selected: true,
              leading: const IconBox(icon: Icons.qr_code_2_rounded, size: 32, iconSize: 16),
              title: 'QRIS',
              subtitle: 'Scan QRIS dari semua e-wallet & mobile banking',
              onTap: () => store.updateFidyahDraft((d) => d.copyWith(paymentMethod: 'QRIS')),
            ),
            const SizedBox(height: 8),
            const SizedBox(height: 12),
            ShButton(label: 'Tinjau Ringkasan Fidyah', block: true, onPressed: _submit),
          ],
        ),
      ),
    );
  }
}

/// Warung makan penyalur fidyah yang terpilih secara acak.
class _RandomUmkmCard extends StatelessWidget {
  const _RandomUmkmCard({required this.umkm});
  final Umkm? umkm;

  @override
  Widget build(BuildContext context) {
    final u = umkm;
    return ShCard(
      soft: true,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          const IconBox(icon: Icons.shuffle_rounded, size: 32, iconSize: 16),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Warung Makan Penyalur (dipilih acak)', style: AppText.caption),
                const SizedBox(height: 2),
                Text(
                  u == null ? 'Belum ada warung makan tersedia' : '${u.name} (${u.area})',
                  style: AppText.label,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// DON-15 — Ringkasan Pembayaran Fidyah.
class FidyahSummaryPage extends ConsumerStatefulWidget {
  const FidyahSummaryPage({super.key});

  @override
  ConsumerState<FidyahSummaryPage> createState() => _FidyahSummaryPageState();
}

class _FidyahSummaryPageState extends ConsumerState<FidyahSummaryPage> {
  bool _processing = false;

  Future<void> _confirm() async {
    final draft = ref.read(appStoreProvider).fidyahDraft;
    if (ref.read(syncEnabledProvider) && draft.paymentProofPath.isEmpty) {
      showShToast(
        context,
        'Unggah screenshot bukti pembayaran QRIS terlebih dahulu agar Admin dapat memverifikasi.',
        ToastType.warning,
      );
      return;
    }
    setState(() => _processing = true);
    await Future<void>.delayed(const Duration(milliseconds: 750));
    if (!mounted) return;
    final tx = ref.read(appStoreProvider.notifier).confirmFidyah();
    showShToast(
      context,
      tx.hasPaymentProof
          ? 'Fidyah & bukti pembayaran QRIS dikirim ke Panel Admin untuk verifikasi!'
          : 'Fidyah tercatat. Unggah bukti pembayaran QRIS untuk verifikasi Admin.',
      ToastType.success,
    );
    context.go('/donor/fidyah');
    context.push('/donor/fidyah/status/${tx.id}');
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appStoreProvider);
    final f = data.fidyahDraft;
    final umkm = data.umkmById(f.umkmId) ?? data.umkms.first;
    final total = AppStore.fidyahTotal(f);
    final portions = AppStore.fidyahPortions(total);

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: ShTopBar(title: 'Ringkasan Pembayaran Fidyah', back: !_processing),
      body: _processing
          ? const ProcessingView(
              title: 'Memverifikasi Pembayaran Fidyah...',
              subtitle: 'Memproses pembayaran QRIS',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                ShCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const StatusBadge('Kewajiban Fidyah', tone: BadgeTone.warning),
                      const SizedBox(height: 8),
                      Text('${f.days} Hari Puasa (${f.people} Orang)', style: AppText.title),
                      const Divider(height: 24),
                      KvRow(label: 'Atas Nama', value: f.donorName),
                      KvRow(label: 'Tarif per Hari', value: formatRupiah(f.ratePerDay)),
                      KvRow(label: 'Konversi Makanan', value: '±$portions Porsi Bergizi'),
                      KvRow(label: 'Warung Makan (acak)', value: umkm.name),
                      if (SurabayaDirectory.recipientById(f.targetRecipientId) case final target?)
                        KvRow(label: 'Lembaga Tujuan', value: target.name),
                      const KvRow(label: 'Metode Bayar', value: 'QRIS'),
                      KvRow(
                        label: 'Total Pembayaran',
                        value: formatRupiah(total),
                        valueStyle: AppText.section.forest.num,
                        last: true,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                ShCard(
                  soft: true,
                  child: SizedBox(
                    width: double.infinity,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('NIAT FIDYAH', style: AppText.micro.muted),
                        const SizedBox(height: 4),
                        Text('"${f.niat}"', style: AppText.bodySm.copyWith(fontStyle: FontStyle.italic)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                PaymentSimulationCard(
                  method: 'QRIS',
                  amount: total,
                  recipientLabel: 'Fidyah · ${umkm.name}',
                ),
                const SizedBox(height: 16),
                PaymentProofPicker(
                  imagePath: f.paymentProofPath,
                  note: f.paymentNote,
                  onImageChanged: (path) => ref
                      .read(appStoreProvider.notifier)
                      .updateFidyahDraft((x) => x.copyWith(paymentProofPath: path)),
                  onNoteChanged: (note) => ref
                      .read(appStoreProvider.notifier)
                      .updateFidyahDraft((x) => x.copyWith(paymentNote: note)),
                ),
                const SizedBox(height: 16),
                ShButton(
                  label: f.paymentProofPath.isNotEmpty
                      ? 'Kirim Fidyah & Bukti Bayar'
                      : 'Konfirmasi & Tunaikan Fidyah',
                  block: true,
                  onPressed: _confirm,
                ),
              ],
            ),
    );
  }
}

/// DON-16 — Status Pembayaran Fidyah.
class FidyahStatusPage extends ConsumerWidget {
  const FidyahStatusPage({super.key, required this.txId});
  final String txId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tx = ref.watch(appStoreProvider.select((s) => s.donationById(txId)));
    if (tx == null || !tx.isFidyah) {
      return const NotFoundScaffold(
        title: 'Status Fidyah',
        heading: 'Transaksi Tidak Ditemukan',
        message: 'Data pembayaran Fidyah tidak ditemukan.',
        actionLabel: 'Ke Fidyah',
        actionRoute: '/donor/fidyah',
      );
    }
    final done = tx.status == DonationStatus.completed;

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Status Pembayaran Fidyah'),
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
                StatusBadge(
                  tx.paymentConfirmationStatus.label,
                  tone: paymentBadgeTone(tx.paymentConfirmationStatus),
                ),
                const SizedBox(height: 8),
                Text('Alhamdulillah, Fidyah Tercatat', style: AppText.title, textAlign: TextAlign.center),
                const SizedBox(height: 4),
                Text(
                  'Semoga Allah menerima amal ibadah Anda dan melimpahkan keberkahan.',
                  style: AppText.bodySm.secondary,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          ShCard(
            child: Column(
              children: [
                KvRow(label: 'ID Transaksi', value: tx.id),
                KvRow(label: 'Atas Nama', value: tx.donorName),
                KvRow(label: 'Jumlah Fidyah', value: '${tx.fidyahDays} Hari'),
                KvRow(label: 'Setara Makanan', value: '${tx.portions} Porsi Bergizi'),
                if (SurabayaDirectory.recipientById(tx.targetRecipientId) case final target?)
                  KvRow(label: 'Lembaga Tujuan', value: target.name),
                KvRow(label: 'Warung Makan Penyalur', value: tx.umkmName),
                KvRow(
                  label: 'Total Bayar',
                  value: formatRupiah(tx.totalAmount),
                  valueStyle: AppText.section.forest.num,
                  last: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          PaymentProofStatusBanner(
            donation: tx,
            onUpload: () => showUploadPaymentProofSheet(context, ref, tx),
            onPreview: () => showPaymentProofPreview(context, tx),
          ),
          const SizedBox(height: 16),
          if (done)
            ShButton(
              label: 'Lihat Bukti Selesai Fidyah',
              icon: Icons.photo_camera_outlined,
              block: true,
              onPressed: () => context.push('/donor/donation/${tx.id}/proof'),
            )
          else
            ShButton(
              label: 'Lacak Live Location Fidyah',
              icon: Icons.navigation_outlined,
              block: true,
              onPressed: () => context.push('/donor/donation/${tx.id}/track'),
            ),
          const SizedBox(height: 8),
          ShButton(
            label: 'Chat Mitra UMKM Penyalur',
            icon: Icons.chat_bubble_outline_rounded,
            variant: ShButtonVariant.outline,
            block: true,
            onPressed: () => context.push('/chat/${tx.id}'),
          ),
          const SizedBox(height: 8),
          ShButton(
            label: 'Kembali ke Beranda Donatur',
            variant: ShButtonVariant.secondary,
            block: true,
            onPressed: () => context.go('/donor/home'),
          ),
        ],
      ),
    );
  }
}
