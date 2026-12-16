import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/widgets/payout_widgets.dart';

/// UMKM — Dompet Saya: saldo hasil pencairan harian, pesanan yang akan cair,
/// riwayat transfer Admin, dan rekening tujuan.
class UmkmWalletPage extends ConsumerWidget {
  const UmkmWalletPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appStoreProvider);
    final s = data.payoutSettings;
    final umkmId = data.myUmkmId;
    final upcoming = data.payoutEligible(umkmId: umkmId);
    final waiting = data.payoutWaiting(umkmId);
    final batches = data.payoutBatchesOf(umkmId);
    final bank = data.bankAccountOf(umkmId);
    final next = s.nextRunAfter(DateTime.now());

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Dompet Saya'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          ShCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Saldo di Dompet', style: AppText.caption),
                const SizedBox(height: 2),
                Text(formatRupiah(data.walletBalance(umkmId)), style: AppText.title.forest.num),
                Text('Menunggu ditransfer Admin ke rekening Anda', style: AppText.caption),
                const Divider(height: 24),
                KvRow(
                  label: 'Cair ${formatDate(next)} pukul ${s.timeLabel}',
                  value: formatRupiah(data.walletUpcoming(umkmId)),
                  valueStyle: AppText.label.forest,
                ),
                KvRow(
                  label: 'Ditahan Shareasa (pesanan belum selesai)',
                  value: formatRupiah(data.escrowHeldAmount(umkmId: umkmId)),
                  valueStyle: AppText.label.copyWith(color: AppColors.orange600),
                ),
                KvRow(label: 'Total Sudah Ditransfer', value: formatRupiah(data.walletTransferred(umkmId)), last: true),
              ],
            ),
          ),
          if (s.testMode) ...[
            const SizedBox(height: 16),
            _TestClaimCard(umkmId: umkmId),
          ],
          const SizedBox(height: 16),
          ShCard(
            child: Row(
              children: [
                const IconBox(icon: Icons.account_balance_outlined, size: 36, iconSize: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.testMode ? 'Rekening Percobaan (Mode Uji)' : 'Rekening Tujuan Transfer', style: AppText.caption),
                      const SizedBox(height: 2),
                      Text(bank.label, style: AppText.label),
                    ],
                  ),
                ),
                if (!s.testMode) ...[
                  const SizedBox(width: 8),
                  ShButton(
                    label: bank.isComplete ? 'Ubah' : 'Isi',
                    variant: ShButtonVariant.secondary,
                    small: true,
                    onPressed: () => _editBank(context, ref, umkmId, bank),
                  ),
                ],
              ],
            ),
          ),
          if (!bank.isComplete) ...[
            const SizedBox(height: 8),
            Text(
              'Isi rekening / e-wallet agar Admin bisa mentransfer saldo Anda.',
              style: AppText.caption.copyWith(color: AppColors.warning),
            ),
          ],
          const SizedBox(height: 16),
          PayoutRulesCard(settings: s),
          const SizedBox(height: 20),
          Text('Akan Cair Berikutnya (${upcoming.length})', style: AppText.cardTitle),
          const SizedBox(height: 8),
          if (upcoming.isEmpty)
            Text('Belum ada pesanan yang memenuhi syarat cair.', style: AppText.caption)
          else
            for (final d in upcoming) _OrderShareRow(donation: d, split: data.splitOf(d), settings: s),
          if (waiting.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text('Dana Ditahan Shareasa (${waiting.length})', style: AppText.cardTitle),
            const SizedBox(height: 4),
            Text(
              'Donatur sudah membayar, dana aman di Shareasa. Cair ke dompet Anda setelah pesanan '
              '"Selesai Tersalurkan" sampai ke penerima.',
              style: AppText.caption,
            ),
            const SizedBox(height: 8),
            for (final d in waiting) _OrderShareRow(donation: d, split: data.splitOf(d), settings: s),
          ],
          const SizedBox(height: 20),
          Text('Riwayat Pencairan', style: AppText.cardTitle),
          const SizedBox(height: 8),
          if (batches.isEmpty)
            Text('Belum ada pencairan.', style: AppText.caption)
          else
            for (final b in batches) ...[
              PayoutBatchTile(batch: b),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }

  Future<void> _editBank(BuildContext context, WidgetRef ref, String umkmId, VendorBankAccount current) async {
    final result = await showShSheet<VendorBankAccount>(
      context,
      title: 'Rekening Tujuan Transfer',
      builder: (ctx) => _BankForm(initial: current),
    );
    if (result == null || !context.mounted) return;
    ref.read(appStoreProvider.notifier).setBankAccount(umkmId, result);
    showShToast(context, 'Rekening pencairan disimpan.', ToastType.success);
  }
}

class _OrderShareRow extends StatelessWidget {
  const _OrderShareRow({required this.donation, required this.split, required this.settings});
  final Donation donation;
  final RevenueSplit split;
  final PayoutSettings settings;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ShCard(
        padding: const EdgeInsets.all(12),
        child: InkWell(
          onTap: () => showRevenueSplitSheet(context, donation, settings, showPlatform: false),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(donation.foodName, style: AppText.label, maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    Text(
                      '${donation.id} · dibayar ${formatRupiah(split.total)}',
                      style: AppText.caption,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('Bagian Anda', style: AppText.micro.muted),
                  Text(formatRupiah(split.vendorShare), style: AppText.label.forest),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BankForm extends StatefulWidget {
  const _BankForm({required this.initial});
  final VendorBankAccount initial;

  @override
  State<_BankForm> createState() => _BankFormState();
}

class _BankFormState extends State<_BankForm> {
  final _formKey = GlobalKey<FormState>();
  late final _bank = TextEditingController(text: widget.initial.bankName);
  late final _number = TextEditingController(text: widget.initial.accountNumber);
  late final _holder = TextEditingController(text: widget.initial.accountHolder);

  @override
  void dispose() {
    _bank.dispose();
    _number.dispose();
    _holder.dispose();
    super.dispose();
  }

  String? _required(String? v) => (v ?? '').trim().isEmpty ? 'Wajib diisi.' : null;

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ShTextField(label: 'Bank / E-Wallet', controller: _bank, hint: 'BCA, BRI, DANA, GoPay…', validator: _required),
          const SizedBox(height: 12),
          ShTextField(
            label: 'Nomor Rekening / HP E-Wallet',
            controller: _number,
            keyboardType: TextInputType.number,
            validator: (v) {
              final t = (v ?? '').trim();
              if (t.isEmpty) return 'Wajib diisi.';
              if (!RegExp(r'^[0-9 -]{6,30}$').hasMatch(t)) return 'Hanya angka (6–30 digit).';
              return null;
            },
          ),
          const SizedBox(height: 12),
          ShTextField(label: 'Atas Nama', controller: _holder, validator: _required),
          const SizedBox(height: 16),
          ShButton(
            label: 'Simpan Rekening',
            block: true,
            onPressed: () {
              if (!_formKey.currentState!.validate()) return;
              Navigator.of(context).pop(
                VendorBankAccount(
                  bankName: _bank.text.trim(),
                  accountNumber: _number.text.trim(),
                  accountHolder: _holder.text.trim(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// MODE UJI: timer mundur 1 menit sejak dana siap cair, lalu vendor bisa mengeklaim
/// sendiri dananya ke dompet (tanpa menunggu pencairan harian).
class _TestClaimCard extends ConsumerStatefulWidget {
  const _TestClaimCard({required this.umkmId});
  final String umkmId;

  @override
  ConsumerState<_TestClaimCard> createState() => _TestClaimCardState();
}

class _TestClaimCardState extends ConsumerState<_TestClaimCard> {
  Timer? _ticker;
  bool _claiming = false;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _claim() async {
    setState(() => _claiming = true);
    final res = await ref.read(appStoreProvider.notifier).claimPayout(widget.umkmId);
    if (!mounted) return;
    setState(() => _claiming = false);
    showShToast(context, res.message, res.ok ? ToastType.success : ToastType.warning);
  }

  static String _mmss(Duration d) =>
      '${d.inMinutes.toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appStoreProvider);
    final amount = data.walletUpcoming(widget.umkmId);
    final readyAt = ref.read(appStoreProvider.notifier).claimReadyAt(widget.umkmId);
    // Dibulatkan ke atas agar tampilan "00:00" baru muncul saat benar-benar bisa diklaim.
    final left = readyAt == null
        ? Duration.zero
        : Duration(seconds: (readyAt.difference(DateTime.now()).inMilliseconds / 1000).ceil());
    final ready = readyAt != null && left <= Duration.zero;
    final syarat = data.payoutSettings.requireCompleted ? 'Lunas & selesai disalurkan' : 'Lunas';

    return ShCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const IconBox(icon: Icons.timer_outlined, size: 36, iconSize: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('MODE UJI · Klaim Dana', style: AppText.micro.muted),
                    Text('Cair 1 menit ke rekening percobaan', style: AppText.label),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (readyAt == null)
            Text(
              'Belum ada dana yang siap cair. Pesanan harus berstatus $syarat dulu, '
              'lalu timer 1 menit akan berjalan.',
              style: AppText.caption,
            )
          else ...[
            Text(
              ready ? 'Siap diklaim' : _mmss(left),
              key: const ValueKey('test-claim-countdown'),
              style: AppText.title.forest.num,
              textAlign: TextAlign.center,
            ),
            Text(
              ready
                  ? 'Dana ${formatRupiah(amount)} siap langsung cair ke rekening percobaan.'
                  : 'Dana ${formatRupiah(amount)} bisa diklaim setelah timer habis.',
              style: AppText.caption,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            ShButton(
              label: ready ? 'Cairkan Sekarang (${formatRupiah(amount)})' : 'Tunggu ${_mmss(left)}',
              icon: Icons.account_balance_wallet_outlined,
              block: true,
              loading: _claiming,
              onPressed: ready && !_claiming ? _claim : null,
            ),
          ],
        ],
      ),
    );
  }
}
