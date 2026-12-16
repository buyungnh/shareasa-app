import 'package:flutter/material.dart';

import '../../core/utils/formatters.dart';
import '../../core/utils/geo.dart' show formatDistance;
import '../../core/utils/payout.dart';
import '../../core/widgets/widgets.dart';
import '../models/models.dart';

String pctLabel(double v) {
  if (v <= 0) return '0%';
  final r = (v * 10).round() / 10;
  return r == r.roundToDouble() ? '${r.toInt()}%' : '${r.toStringAsFixed(1).replaceAll('.', ',')}%';
}

/// Rincian pembayaran donatur yang transparan & seragam di semua halaman:
/// harga makanan, pajak restoran, ongkir, biaya admin, PPN, diskon, dan total.
class PaymentBreakdown extends StatelessWidget {
  const PaymentBreakdown({
    super.key,
    required this.charges,
    required this.foodLabel,
    this.shippingLabel,
    this.shippingPending = false,
    this.adminFeeLabel = 'Biaya Admin Shareasa',
    this.voucherCode = '',
    this.currency = 'IDR',
    this.totalLabel = 'Total Pembayaran',
    this.showNote = true,
  });

  final OrderCharges charges;
  final String foodLabel;

  /// `null` = baris ongkir disembunyikan bila 0 (mis. fidyah).
  final String? shippingLabel;

  /// Ongkir belum bisa dihitung (lokasi/tujuan belum lengkap).
  final bool shippingPending;
  final String adminFeeLabel;
  final String voucherCode;
  final String currency;
  final String totalLabel;
  final bool showNote;

  String _money(int v) => formatCurrency(v, currency);

  @override
  Widget build(BuildContext context) {
    final c = charges;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KvRow(label: foodLabel, value: _money(c.food)),
        if (c.foodTax > 0)
          KvRow(label: 'Pajak Restoran (${pctLabel(c.restaurantTaxPercent)})', value: _money(c.foodTax)),
        if (shippingLabel != null && (c.shipping > 0 || shippingPending))
          KvRow(label: shippingLabel!, value: shippingPending ? 'Belum bisa dihitung' : _money(c.shipping)),
        if (c.adminFee > 0) KvRow(label: adminFeeLabel, value: _money(c.adminFee)),
        if (c.adminTax > 0)
          KvRow(label: 'PPN ${pctLabel(c.adminVatPercent)} atas Biaya Admin', value: _money(c.adminTax)),
        if (c.discount > 0)
          KvRow(
            label: voucherCode.isEmpty ? 'Diskon Voucher' : 'Diskon Voucher ($voucherCode)',
            value: '-${_money(c.discount)}',
            valueStyle: AppText.bodySm.w700.success.num,
          ),
        KvRow(
          label: totalLabel,
          value: _money(c.total),
          valueStyle: AppText.title.forest.num,
          last: true,
        ),
        if (showNote && c.totalTax > 0) ...[
          const SizedBox(height: 6),
          Text(
            [
              if (c.foodTax > 0) 'Pajak restoran diteruskan ke warung untuk disetor.',
              if (c.adminTax > 0) 'PPN biaya admin disetor oleh Shareasa.',
            ].join(' '),
            style: AppText.micro.muted,
          ),
        ],
      ],
    );
  }
}

/// Kartu "Rincian Pembayaran" untuk pesanan yang sudah dibuat (struk donatur).
class DonationReceiptCard extends StatelessWidget {
  const DonationReceiptCard({super.key, required this.donation, this.title = 'Rincian Pembayaran'});
  final Donation donation;
  final String title;

  @override
  Widget build(BuildContext context) {
    final d = donation;
    final unit = d.portions > 0 && d.unitPrice > 0 ? ' × ${formatRupiah(d.unitPrice)}' : '';
    return ShCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: AppText.cardTitle),
          const SizedBox(height: 8),
          PaymentBreakdown(
            charges: OrderCharges.of(d),
            foodLabel: d.isFidyah ? 'Nilai Fidyah' : 'Harga Makanan (${d.portions}$unit)',
            shippingLabel:
                'Ongkir (${d.courier}${d.distanceKm == null ? '' : ' · ${formatDistance(d.distanceKm!)}'})',
            voucherCode: d.voucherCode,
            currency: d.currency.isEmpty ? 'IDR' : d.currency,
          ),
          const SizedBox(height: 8),
          KvRow(label: 'Metode Pembayaran', value: d.paymentMethod),
          KvRow(label: 'Status Pembayaran', value: d.paymentConfirmationStatus.label, last: true),
        ],
      ),
    );
  }
}
