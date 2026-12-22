import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/widgets/payout_widgets.dart';

/// Panel Admin — Pencairan dana harian ke dompet vendor UMKM.
class AdminPayoutsPage extends ConsumerWidget {
  const AdminPayoutsPage({super.key});

  Future<void> _runNow(BuildContext context, WidgetRef ref) async {
    final yes = await showShConfirm(
      context,
      title: 'Jalankan Pencairan Sekarang?',
      message: 'Bagian vendor dari semua pesanan yang memenuhi syarat akan dipindahkan ke dompet vendor '
          'sekarang juga (tanpa menunggu jadwal).',
      confirmLabel: 'Ya, Cairkan',
    );
    if (!yes || !context.mounted) return;
    final batches = ref.read(appStoreProvider.notifier).runDailyPayout();
    showShToast(
      context,
      batches.isEmpty
          ? 'Belum ada pesanan yang memenuhi syarat cair.'
          : '${batches.length} pencairan dibuat · total ${formatRupiah(batches.fold<int>(0, (s, b) => s + b.amount))}.',
      batches.isEmpty ? ToastType.normal : ToastType.success,
    );
  }

  Future<void> _markTransferred(BuildContext context, WidgetRef ref, PayoutBatch b, VendorBankAccount bank) async {
    final noteCtrl = TextEditingController();
    final note = await showShModal<String>(
      context,
      title: 'Tandai Sudah Ditransfer',
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Pastikan ${formatRupiah(b.amount)} sudah Anda transfer ke ${b.umkmName}.',
            style: AppText.caption,
          ),
          const SizedBox(height: 4),
          Text('Rekening: ${bank.label}', style: AppText.caption.w700),
          const SizedBox(height: 12),
          ShTextField(label: 'Catatan / No. Referensi (opsional)', controller: noteCtrl),
        ],
      ),
      actionsBuilder: (ctx) => [
        Expanded(
          child: ShButton(label: 'Batal', variant: ShButtonVariant.ghost, onPressed: () => Navigator.of(ctx).pop()),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ShButton(label: 'Sudah Ditransfer', onPressed: () => Navigator.of(ctx).pop(noteCtrl.text.trim())),
        ),
      ],
    );
    noteCtrl.dispose();
    if (note == null || !context.mounted) return;
    ref.read(appStoreProvider.notifier).adminMarkPayoutTransferred(b.id, note: note);
    showShToast(context, 'Pencairan ${b.id} ditandai sudah ditransfer.', ToastType.success);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appStoreProvider);
    final s = data.payoutSettings;
    final eligible = data.payoutEligible();
    final pending = data.payoutBatches.where((b) => !b.isTransferred).toList();
    final done = data.payoutBatches.where((b) => b.isTransferred).toList();
    final toTransfer = pending.fold<int>(0, (t, b) => t + b.amount);
    final upcomingVendor = eligible.fold<int>(0, (t, d) => t + data.splitOf(d).vendorShare);
    final upcomingPlatform = eligible.fold<int>(0, (t, d) => t + data.splitOf(d).platformShare);
    final earned = data.payoutBatches.fold<int>(0, (t, b) => t + b.platformTotal);
    // PPN biaya admin dari semua pesanan Lunas (ditahan Admin untuk disetor, bukan keuntungan).
    final vatHeld = data.donations
        .where((d) => d.paymentConfirmationStatus == PaymentConfirmationStatus.confirmed)
        .fold<int>(0, (t, d) => t + d.adminTax);

    final byVendor = <String, List<Donation>>{};
    for (final d in eligible) {
      byVendor.putIfAbsent(d.umkmId, () => []).add(d);
    }

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Pencairan Vendor', back: false),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final k in [
                ('Dana Ditahan (Escrow)', formatRupiah(data.escrowHeldAmount()), Icons.lock_outline_rounded),
                ('Perlu Ditransfer', formatRupiah(toTransfer), Icons.outbox_outlined),
                ('Cair ${s.timeLabel} (Vendor)', formatRupiah(upcomingVendor), Icons.schedule_outlined),
                ('Untung Shareasa (Cair)', formatRupiah(earned), Icons.savings_outlined),
                ('Untung Shareasa (Akan Cair)', formatRupiah(upcomingPlatform), Icons.trending_up_rounded),
                ('PPN Perlu Disetor', formatRupiah(vatHeld), Icons.account_balance_outlined),
              ])
                SizedBox(width: 165, child: KpiCard(label: k.$1, value: k.$2, icon: k.$3)),
            ],
          ),
          const SizedBox(height: 16),
          ShButton(
            label: 'Jalankan Pencairan Sekarang',
            icon: Icons.play_circle_outline_rounded,
            block: true,
            onPressed: () => _runNow(context, ref),
          ),
          const SizedBox(height: 4),
          Text(
            s.enabled
                ? 'Otomatis setiap hari pukul ${s.timeLabel} WIB.'
                : 'Pencairan otomatis sedang nonaktif. Gunakan tombol di atas.',
            style: AppText.caption,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          ShCard(
            child: Row(
              children: [
                const IconBox(icon: Icons.timer_outlined, size: 36, iconSize: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Mode Uji: Cair 1 Menit', style: AppText.label),
                      Text(
                        'Untuk testing. Vendor bisa klaim dana sendiri 1 menit setelah pesanan siap cair '
                        '(timer mundur di Dompet Saya). Matikan setelah selesai menguji.',
                        style: AppText.caption,
                      ),
                    ],
                  ),
                ),
                Switch(
                  key: const ValueKey('payout-test-mode'),
                  value: s.testMode,
                  onChanged: (v) {
                    ref.read(appStoreProvider.notifier).adminSetPayoutTestMode(v);
                    showShToast(
                      context,
                      v ? 'Mode uji aktif: vendor bisa klaim dana 1 menit.' : 'Mode uji dimatikan.',
                      ToastType.success,
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text('Perlu Ditransfer (${pending.length})', style: AppText.cardTitle),
          const SizedBox(height: 8),
          if (pending.isEmpty)
            Text('Tidak ada saldo vendor yang menunggu transfer.', style: AppText.caption)
          else
            for (final b in pending) ...[
              Builder(
                builder: (_) {
                  final effectiveBank = (b.bankName.isNotEmpty && b.accountNumber.isNotEmpty)
                      ? VendorBankAccount(
                          bankName: b.bankName,
                          accountNumber: b.accountNumber,
                          accountHolder: b.accountHolder,
                        )
                      : data.bankAccountOf(b.umkmId);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      PayoutBatchTile(
                        batch: b,
                        showVendor: true,
                        trailing: ShButton(
                          label: 'Sudah Ditransfer',
                          small: true,
                          onPressed: () => _markTransferred(context, ref, b, effectiveBank),
                        ),
                      ),
                      if (b.bankLabel.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4, bottom: 10, left: 4),
                          child: Text('Rekening: ${effectiveBank.label}', style: AppText.caption),
                        )
                      else
                        const SizedBox(height: 10),
                    ],
                  );
                },
              ),
            ],
          const SizedBox(height: 12),
          Text('Akan Cair Berikutnya (${eligible.length} pesanan)', style: AppText.cardTitle),
          const SizedBox(height: 8),
          if (byVendor.isEmpty)
            Text('Belum ada pesanan yang memenuhi syarat cair.', style: AppText.caption)
          else
            for (final e in byVendor.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ShCard(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(data.umkmById(e.key)?.name ?? e.value.first.umkmName, style: AppText.label),
                      const SizedBox(height: 6),
                      for (final d in e.value)
                        InkWell(
                          onTap: () => showRevenueSplitSheet(context, d, s),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(d.id, style: AppText.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
                                ),
                                Text(
                                  'Vendor ${formatRupiah(data.splitOf(d).vendorShare)}',
                                  style: AppText.caption.w700,
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          const SizedBox(height: 12),
          _PayoutSettingsForm(settings: s),
          const SizedBox(height: 20),
          Text('Riwayat Transfer (${done.length})', style: AppText.cardTitle),
          const SizedBox(height: 8),
          if (done.isEmpty)
            Text('Belum ada transfer.', style: AppText.caption)
          else
            for (final b in done) ...[
              PayoutBatchTile(batch: b, showVendor: true),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }
}

class _PayoutSettingsForm extends ConsumerStatefulWidget {
  const _PayoutSettingsForm({required this.settings});
  final PayoutSettings settings;

  @override
  ConsumerState<_PayoutSettingsForm> createState() => _PayoutSettingsFormState();
}

class _PayoutSettingsFormState extends ConsumerState<_PayoutSettingsForm> {
  final _formKey = GlobalKey<FormState>();
  late final _commission = TextEditingController(text: _num(widget.settings.commissionPercent));
  late final _fidyah = TextEditingController(text: _num(widget.settings.fidyahCommissionPercent));
  late final _restoTax = TextEditingController(text: _num(widget.settings.restaurantTaxPercent));
  late final _vat = TextEditingController(text: _num(widget.settings.adminVatPercent));
  late final _time = TextEditingController(text: widget.settings.timeLabel);
  late final _min = TextEditingController(text: '${widget.settings.minPayout}');
  late bool _gosendToVendor = widget.settings.gosendShippingToVendor;
  late bool _vendorToVendor = widget.settings.vendorShippingToVendor;
  late bool _enabled = widget.settings.enabled;

  static String _num(double v) => v == v.roundToDouble() ? '${v.toInt()}' : '$v';

  @override
  void dispose() {
    _commission.dispose();
    _fidyah.dispose();
    _restoTax.dispose();
    _vat.dispose();
    _time.dispose();
    _min.dispose();
    super.dispose();
  }

  String? _percent(String? v) {
    final x = double.tryParse((v ?? '').replaceAll(',', '.').trim());
    if (x == null || x < 0 || x > 100) return 'Isi 0–100.';
    return null;
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final hm = _time.text.trim().split(':');
    final next = widget.settings.copyWith(
      commissionPercent: double.parse(_commission.text.replaceAll(',', '.').trim()),
      fidyahCommissionPercent: double.parse(_fidyah.text.replaceAll(',', '.').trim()),
      restaurantTaxPercent: double.parse(_restoTax.text.replaceAll(',', '.').trim()),
      adminVatPercent: double.parse(_vat.text.replaceAll(',', '.').trim()),
      payoutHour: int.parse(hm[0]),
      payoutMinute: int.parse(hm[1]),
      requireCompleted: true, // escrow: selalu tunggu selesai disalurkan
      minPayout: int.tryParse(_min.text.trim()) ?? 0,
      gosendShippingToVendor: _gosendToVendor,
      vendorShippingToVendor: _vendorToVendor,
      enabled: _enabled,
    );
    ref.read(appStoreProvider.notifier).adminUpdatePayoutSettings(next);
    showShToast(context, 'Pengaturan pencairan disimpan.', ToastType.success);
  }

  Widget _toggle(String title, String subtitle, bool value, ValueChanged<bool> onChanged) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppText.label),
                  Text(subtitle, style: AppText.caption),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ShToggle(value: value, onChanged: onChanged),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final digits = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))];
    return ShCard(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Pengaturan Pencairan', style: AppText.cardTitle),
            const SizedBox(height: 4),
            Text('Semua aturan bisa diubah kapan saja; berlaku untuk pencairan berikutnya.', style: AppText.caption),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: ShTextField(
                    label: 'Komisi Makanan (%)',
                    controller: _commission,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: digits,
                    validator: _percent,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ShTextField(
                    label: 'Komisi Fidyah (%)',
                    controller: _fidyah,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: digits,
                    validator: _percent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: ShTextField(
                    label: 'Pajak Restoran (%)',
                    controller: _restoTax,
                    helper: '0 = tidak dipungut',
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: digits,
                    validator: _percent,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ShTextField(
                    label: 'PPN Biaya Admin (%)',
                    controller: _vat,
                    helper: '0 = tidak dipungut',
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: digits,
                    validator: _percent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: ShTextField(
                    label: 'Jam Cair (WIB)',
                    controller: _time,
                    hint: '23:59',
                    validator: (v) => RegExp(r'^([01][0-9]|2[0-3]):[0-5][0-9]$').hasMatch((v ?? '').trim())
                        ? null
                        : 'Format JJ:MM',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ShTextField(
                    label: 'Minimum Cair (Rp)',
                    controller: _min,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _toggle('Pencairan Otomatis', 'Jalan setiap hari pada jam cair.', _enabled, (v) => setState(() => _enabled = v)),
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  const Icon(Icons.lock_outline_rounded, size: 18, color: AppColors.forest700),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Escrow: Wajib Selesai Disalurkan', style: AppText.label),
                        Text(
                          'Selalu aktif. Dana ditahan Shareasa sampai pesanan sampai ke penerima.',
                          style: AppText.caption,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            _toggle(
              'Ongkir "Diantar Vendor" ke Vendor',
              'Vendor yang mengantar mendapat ongkirnya.',
              _vendorToVendor,
              (v) => setState(() => _vendorToVendor = v),
            ),
            _toggle(
              'Ongkir GoSend ke Vendor',
              'Nonaktif = tetap di Admin untuk bayar driver.',
              _gosendToVendor,
              (v) => setState(() => _gosendToVendor = v),
            ),
            const SizedBox(height: 4),
            ShButton(label: 'Simpan Pengaturan', block: true, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
