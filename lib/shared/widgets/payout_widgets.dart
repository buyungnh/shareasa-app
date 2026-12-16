import 'package:flutter/material.dart';

import '../../core/utils/formatters.dart';
import '../../core/utils/payout.dart';
import '../../core/widgets/widgets.dart';
import '../models/models.dart';

String _pct(double v) => v == v.roundToDouble() ? '${v.toInt()}%' : '${v.toStringAsFixed(1)}%';

/// Rincian pembagian uang satu pesanan antara vendor & Shareasa.
class RevenueSplitDetail extends StatelessWidget {
  const RevenueSplitDetail({super.key, required this.split, this.showPlatform = true});
  final RevenueSplit split;
  final bool showPlatform;

  @override
  Widget build(BuildContext context) {
    final s = split;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KvRow(label: 'Dibayar Donatur (masuk Admin)', value: formatRupiah(s.total)),
        KvRow(label: 'Nilai Makanan', value: formatRupiah(s.foodSubtotal)),
        KvRow(label: 'Komisi Shareasa (${_pct(s.commissionPercent)})', value: '-${formatRupiah(s.commission)}'),
        if (s.shipping > 0)
          KvRow(
            label: s.shippingToVendor > 0 ? 'Ongkir (antar sendiri)' : 'Ongkir (tetap di Admin)',
            value: s.shippingToVendor > 0 ? '+${formatRupiah(s.shippingToVendor)}' : formatRupiah(0),
          ),
        KvRow(
          label: 'Bagian Vendor',
          value: formatRupiah(s.vendorShare),
          valueStyle: AppText.label.forest,
          last: !showPlatform,
        ),
        if (showPlatform) ...[
          const Divider(height: 16),
          KvRow(label: 'Komisi', value: formatRupiah(s.commission)),
          if (s.serviceFee > 0) KvRow(label: 'Biaya Layanan', value: formatRupiah(s.serviceFee)),
          if (s.shippingKeptByAdmin > 0)
            KvRow(label: 'Ongkir GoSend (untuk bayar driver)', value: formatRupiah(s.shippingKeptByAdmin)),
          if (s.discount > 0) KvRow(label: 'Diskon Voucher (ditanggung Shareasa)', value: '-${formatRupiah(s.discount)}'),
          KvRow(label: 'Bagian Shareasa', value: formatRupiah(s.platformShare), valueStyle: AppText.label, last: true),
        ],
      ],
    );
  }
}

/// Penjelasan singkat aturan pencairan yang sedang berlaku.
class PayoutRulesCard extends StatelessWidget {
  const PayoutRulesCard({super.key, required this.settings});
  final PayoutSettings settings;

  @override
  Widget build(BuildContext context) {
    final s = settings;
    final lines = [
      'Pembayaran QRIS donatur masuk ke rekening Admin Shareasa.',
      'Setiap hari pukul ${s.timeLabel} WIB, bagian vendor otomatis masuk dompet${s.enabled ? '' : ' (sedang dinonaktifkan Admin)'}.',
      s.requireCompleted
          ? 'Pesanan ikut cair bila sudah Lunas dan selesai disalurkan.'
          : 'Pesanan ikut cair begitu pembayarannya Lunas.',
      'Komisi Shareasa ${_pct(s.commissionPercent)} dari nilai makanan'
          '${s.fidyahCommissionPercent == s.commissionPercent ? '' : ' (fidyah ${_pct(s.fidyahCommissionPercent)})'}.',
      s.vendorShippingToVendor
          ? 'Ongkir "Diantar Vendor" 100% untuk vendor.'
          : 'Ongkir "Diantar Vendor" tetap di Admin.',
      s.gosendShippingToVendor
          ? 'Ongkir GoSend diteruskan ke vendor.'
          : 'Ongkir GoSend tetap di Admin untuk membayar driver.',
      if (s.minPayout > 0) 'Saldo di bawah ${formatRupiah(s.minPayout)} dibawa ke hari berikutnya.',
      'Admin mentransfer saldo ke rekening vendor lalu menandai "Sudah Ditransfer".',
    ];
    return ShCard(
      soft: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Aturan Pencairan', style: AppText.cardTitle),
          const SizedBox(height: 8),
          for (final l in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('•  ', style: AppText.caption),
                  Expanded(child: Text(l, style: AppText.caption)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Satu baris pencairan harian.
class PayoutBatchTile extends StatelessWidget {
  const PayoutBatchTile({super.key, required this.batch, this.showVendor = false, this.trailing});
  final PayoutBatch batch;
  final bool showVendor;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final b = batch;
    return ShCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  showVendor ? b.umkmName : 'Pencairan ${b.date}',
                  style: AppText.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: StatusBadge(
                    b.status.label,
                    tone: b.isTransferred ? BadgeTone.success : BadgeTone.warning,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${b.id} · ${b.orderCount} pesanan${showVendor ? ' · ${b.date}' : ''}',
            style: AppText.caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(child: Text(formatRupiah(b.amount), style: AppText.section.forest.num)),
              ?trailing,
            ],
          ),
          if (b.isTransferred && (b.transferredAt.isNotEmpty || b.note.isNotEmpty)) ...[
            const SizedBox(height: 4),
            Text(
              [if (b.transferredAt.isNotEmpty) 'Ditransfer ${b.transferredAt}', if (b.note.isNotEmpty) b.note].join(' · '),
              style: AppText.caption,
            ),
          ],
        ],
      ),
    );
  }
}

/// Lembar rincian bagi hasil untuk satu pesanan.
Future<void> showRevenueSplitSheet(BuildContext context, Donation d, PayoutSettings s, {bool showPlatform = true}) =>
    showShSheet<void>(
      context,
      title: 'Rincian ${d.id}',
      builder: (_) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(d.foodName, style: AppText.label),
            const SizedBox(height: 4),
            Text('Kurir: ${d.courier}', style: AppText.caption),
            const SizedBox(height: 12),
            RevenueSplitDetail(split: Payout.split(d, s), showPlatform: showPlatform),
          ],
        ),
      ),
    );
