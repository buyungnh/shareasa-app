import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/widgets/payout_widgets.dart';

/// UMKM — Dompet & Pencairan Dana:
/// Setiap transaksi berstatus Lunas (ACC Admin & UMKM) otomatis masuk ke Saldo Rekening Shareasa,
/// lalu pemilik UMKM mengonfirmasi Pencairan Dana langsung ke rekening tujuan.
class UmkmWalletPage extends ConsumerWidget {
  const UmkmWalletPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appStoreProvider);
    final s = data.payoutSettings;
    final umkmId = data.myUmkmId;
    final balance = data.walletBalance(umkmId);
    final transferred = data.walletTransferred(umkmId);
    final pendingAcc = data.pendingPaymentAccFor(umkmId);
    final creditedOrders = data.walletCreditedOrders(umkmId);
    final batches = data.payoutBatchesOf(umkmId);
    final pendingTransferTotal =
        batches.where((b) => !b.isTransferred).fold<int>(0, (sum, b) => sum + b.amount);
    final bank = data.bankAccountOf(umkmId);

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Dompet & Pencairan Dana'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          ShCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const IconBox(icon: Icons.account_balance_wallet_outlined, size: 36, iconSize: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Saldo Rekening Shareasa', style: AppText.caption),
                          Text(formatRupiah(balance), style: AppText.title.forest.num),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Otomatis masuk dari setiap transaksi Lunas (ACC Admin & UMKM).',
                  style: AppText.caption,
                ),
                const Divider(height: 22),
                KvRow(label: 'Total Sudah Dicairkan', value: formatRupiah(transferred)),
                if (pendingTransferTotal > 0)
                  KvRow(
                    label: 'Menunggu Transfer Admin',
                    value: formatRupiah(pendingTransferTotal),
                    valueStyle: AppText.label.withColor(AppColors.orange600),
                  ),
                KvRow(
                  label: 'Menunggu ACC Lunas',
                  value: '${pendingAcc.length} transaksi',
                  valueStyle: pendingAcc.isEmpty ? AppText.label : AppText.label.withColor(AppColors.orange600),
                  last: true,
                ),
                const SizedBox(height: 14),
                ShButton(
                  label: balance > 0 ? 'Cairkan Dana (${formatRupiah(balance)})' : 'Saldo Belum Tersedia',
                  icon: Icons.outbox_rounded,
                  block: true,
                  onPressed: balance > 0
                      ? () => _openWithdraw(context, ref, umkmId, balance, bank, s)
                      : null,
                ),
                if (balance <= 0) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Saldo bertambah otomatis setelah transaksi berstatus Lunas (ACC Admin & UMKM).',
                    style: AppText.micro.muted,
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
          ),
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
                      Text(
                        s.testMode ? 'Rekening Tujuan (Mode Uji)' : 'Rekening Tujuan Pencairan',
                        style: AppText.caption,
                      ),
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
              'Isi rekening / e-wallet terlebih dahulu agar Anda bisa mencairkan saldo.',
              style: AppText.caption.copyWith(color: AppColors.warning),
            ),
          ],
          const SizedBox(height: 16),
          PayoutRulesCard(settings: s),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: Text('Riwayat Dana Masuk (${creditedOrders.length})', style: AppText.cardTitle),
              ),
              if (pendingAcc.isNotEmpty)
                TextButton(
                  onPressed: () => context.go('/umkm/distributions'),
                  child: Text('${pendingAcc.length} Perlu ACC →', style: AppText.caption.w700.forest),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (creditedOrders.isEmpty)
            Text('Belum ada transaksi Lunas yang masuk ke saldo Anda.', style: AppText.caption)
          else
            for (final d in creditedOrders) _OrderShareRow(donation: d, split: data.splitOf(d), settings: s),
          const SizedBox(height: 20),
          Text('Riwayat Pencairan Dana (${batches.length})', style: AppText.cardTitle),
          const SizedBox(height: 8),
          if (batches.isEmpty)
            Text('Belum ada riwayat pencairan.', style: AppText.caption)
          else
            for (final b in batches) ...[
              PayoutBatchTile(batch: b),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }

  Future<void> _openWithdraw(
    BuildContext context,
    WidgetRef ref,
    String umkmId,
    int balance,
    VendorBankAccount bank,
    PayoutSettings settings,
  ) async {
    var activeBank = bank;
    if (!activeBank.isComplete && !settings.testMode) {
      final saved = await showShSheet<VendorBankAccount>(
        context,
        title: 'Isi Rekening Tujuan Dulu',
        builder: (ctx) => _BankForm(initial: activeBank),
      );
      if (saved == null || !context.mounted) return;
      ref.read(appStoreProvider.notifier).setBankAccount(umkmId, saved);
      activeBank = saved;
    }
    if (!context.mounted) return;
    await showShSheet<void>(
      context,
      title: 'Konfirmasi Pencairan Dana',
      builder: (ctx) => _WithdrawConfirmSheet(
        umkmId: umkmId,
        balance: balance,
        bank: activeBank,
        minPayout: settings.minPayout,
        onEditBank: settings.testMode
            ? null
            : () async {
                Navigator.of(ctx).pop();
                await _editBank(context, ref, umkmId, activeBank);
              },
      ),
    );
  }

  Future<void> _editBank(BuildContext context, WidgetRef ref, String umkmId, VendorBankAccount current) async {
    final result = await showShSheet<VendorBankAccount>(
      context,
      title: 'Rekening Tujuan Pencairan',
      builder: (ctx) => _BankForm(initial: current),
    );
    if (result == null || !context.mounted) return;
    ref.read(appStoreProvider.notifier).setBankAccount(umkmId, result);
    showShToast(context, 'Rekening pencairan disimpan.', ToastType.success);
  }
}

class _WithdrawConfirmSheet extends ConsumerStatefulWidget {
  const _WithdrawConfirmSheet({
    required this.umkmId,
    required this.balance,
    required this.bank,
    required this.minPayout,
    this.onEditBank,
  });

  final String umkmId;
  final int balance;
  final VendorBankAccount bank;
  final int minPayout;
  final VoidCallback? onEditBank;

  @override
  ConsumerState<_WithdrawConfirmSheet> createState() => _WithdrawConfirmSheetState();
}

class _WithdrawConfirmSheetState extends ConsumerState<_WithdrawConfirmSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _amountCtrl = TextEditingController(text: '${widget.balance}');
  final _noteCtrl = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final amount = int.tryParse(_amountCtrl.text.trim()) ?? 0;
    setState(() => _submitting = true);
    final res = await ref.read(appStoreProvider.notifier).umkmWithdrawFunds(
          widget.umkmId,
          amount: amount,
          note: _noteCtrl.text.trim(),
        );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (res.ok) {
      Navigator.of(context).pop();
      showShToast(context, res.message, ToastType.success);
    } else {
      showShToast(context, res.message, ToastType.warning);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ShCard(
            soft: true,
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                KvRow(label: 'Saldo Tersedia', value: formatRupiah(widget.balance), valueStyle: AppText.label.forest),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Rekening Tujuan', style: AppText.micro.muted),
                          Text(widget.bank.label, style: AppText.caption.w700),
                        ],
                      ),
                    ),
                    if (widget.onEditBank != null)
                      TextButton(onPressed: widget.onEditBank, child: const Text('Ubah')),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ShTextField(
            label: 'Nominal Pencairan (Rp)',
            controller: _amountCtrl,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            validator: (v) {
              final n = int.tryParse((v ?? '').trim());
              if (n == null || n <= 0) return 'Masukkan nominal lebih dari Rp 0.';
              if (n > widget.balance) return 'Nominal melebihi saldo (${formatRupiah(widget.balance)}).';
              if (widget.minPayout > 0 && n < widget.minPayout) {
                return 'Minimal pencairan ${formatRupiah(widget.minPayout)}.';
              }
              return null;
            },
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: ShChip(
              label: 'Tarik Semua (${formatRupiah(widget.balance)})',
              active: _amountCtrl.text.trim() == '${widget.balance}',
              onTap: () => setState(() => _amountCtrl.text = '${widget.balance}'),
            ),
          ),
          const SizedBox(height: 12),
          ShTextField(
            label: 'Catatan Pencairan (Opsional)',
            controller: _noteCtrl,
            hint: 'Misal: Pencairan omzet harian',
          ),
          const SizedBox(height: 8),
          Text(
            'Saldo akan ditahan dan pengajuan masuk antrean transfer Admin Shareasa.',
            style: AppText.micro.muted,
          ),
          const SizedBox(height: 14),
          ShButton(
            label: 'Ajukan Pencairan Dana',
            icon: Icons.verified_rounded,
            block: true,
            loading: _submitting,
            onPressed: _submitting ? null : _submit,
          ),
        ],
      ),
    );
  }
}

class _OrderShareRow extends StatelessWidget {
  const _OrderShareRow({required this.donation, required this.split, required this.settings});
  final Donation donation;
  final RevenueSplit split;
  final PayoutSettings settings;

  @override
  Widget build(BuildContext context) {
    final share = donation.vendorShareAmount ?? split.vendorShare;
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
                      '${donation.id} · dibayar ${formatRupiah(donation.totalAmount)}'
                      '${donation.isPaidOut ? ' · Sudah dicairkan' : ' · Masuk saldo'}',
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
                  Text('+${formatRupiah(share)}', style: AppText.label.forest),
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
