import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/data/sync_service.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../auth/state/auth_controller.dart';

/// UMKM — Dasbor Analitik Pembelian & Performa Toko.
class UmkmAnalyticsPage extends ConsumerWidget {
  const UmkmAnalyticsPage({super.key});

  String _buildCsvReport(AppData data, String umkmId, String storeName, UmkmAnalyticsSummary s) {
    final orders = data.donations.where((d) => d.umkmId == umkmId).toList();
    final buf = StringBuffer()
      ..writeln('Toko,$storeName')
      ..writeln('Total Omzet (IDR),${s.totalGmv}')
      ..writeln('Pendapatan Bersih Vendor (IDR),${s.netRevenue}')
      ..writeln('Saldo Dompet (IDR),${s.walletBalance}')
      ..writeln('Total Dicairkan (IDR),${s.totalWithdrawn}')
      ..writeln('Total Pembelian,${s.totalOrders}')
      ..writeln('Pembelian Lunas,${s.paidOrders}')
      ..writeln('Pesanan Selesai,${s.completedOrders}')
      ..writeln('Porsi Terjual,${s.totalPortions}')
      ..writeln('Rata-rata Order AOV (IDR),${s.aov}')
      ..writeln('Rating Toko,${s.averageRating}')
      ..writeln('')
      ..writeln('Kode Transaksi,Produk,Donatur,Porsi,Total (IDR),Status Bayar,Status Distribusi,Kurir');
    for (final d in orders) {
      buf.writeln(
        '${d.id},"${d.foodName.replaceAll('"', '')}","${d.donorName.replaceAll('"', '')}",${d.portions},${d.totalAmount},${d.paymentStatusDb},${d.status.name},"${d.courier}"',
      );
    }
    return buf.toString();
  }

  void _exportCsv(BuildContext context, AppData data, String umkmId, String storeName, UmkmAnalyticsSummary s) {
    final csv = _buildCsvReport(data, umkmId, storeName, s);
    Clipboard.setData(ClipboardData(text: csv));
    showShModal<void>(
      context,
      title: 'Laporan Analitik Toko (CSV)',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const StatusBadge('Disalin ke papan klip!', icon: Icons.check_circle_outline_rounded, tone: BadgeTone.success),
          const SizedBox(height: 10),
          Container(
            constraints: const BoxConstraints(maxHeight: 240),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.cream50,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.border),
            ),
            child: SingleChildScrollView(
              child: SelectableText(csv, style: AppText.micro.num),
            ),
          ),
        ],
      ),
      actionsBuilder: (ctx) => [
        Expanded(child: ShButton(label: 'Tutup', onPressed: () => Navigator.of(ctx).pop())),
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appStoreProvider);
    final isDemo = ref.watch(authControllerProvider.select((a) => a.isDemo));
    final umkmId = data.myUmkmId;
    final prof = data.profileOf(AppRole.umkm);
    final storeName = prof.storeName.isEmpty ? (data.umkmById(umkmId)?.name ?? prof.name) : prof.storeName;
    final s = data.effectiveUmkmAnalytics(umkmId);

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: ShTopBar(
        title: 'Analitik UMKM',
        actions: [
          ShIconButton(
            icon: Icons.refresh_rounded,
            style: ShIconButtonStyle.soft,
            iconSize: 18,
            tooltip: 'Muat Ulang Analitik',
            onTap: () {
              ref.read(syncServiceProvider).refresh();
              showShToast(context, 'Data analitik toko diperbarui.', ToastType.success);
            },
          ),
          const SizedBox(width: 6),
          ShButton(
            label: 'Ekspor CSV',
            icon: Icons.download_rounded,
            variant: ShButtonVariant.secondary,
            small: true,
            onPressed: () => _exportCsv(context, data, umkmId, storeName, s),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final cols = constraints.maxWidth >= 900 ? 4 : 2;
          final cardW = (constraints.maxWidth - 32 - 10 * (cols - 1)) / cols;
          final maxTrendRev = s.dailyTrend.fold<int>(0, (m, p) => max(m, p.revenue));
          final funnelBase = max(1, max(s.productViews, s.totalOrders));

          final kpis = [
            (
              'Total Omzet',
              formatRupiah(s.totalGmv),
              'Pendapatan bersih: ${formatRupiah(s.netRevenue)}',
              AppColors.forest700,
              null as VoidCallback?,
            ),
            (
              'Total Pembelian',
              '${s.totalOrders} Transaksi',
              '${s.paidOrders} lunas · ${s.completedOrders} selesai',
              AppColors.orange600,
              () => context.go('/umkm/distributions'),
            ),
            (
              'Porsi Terjual',
              '${s.totalPortions} Porsi',
              'Rata-rata ${formatRupiah(s.aov)} / order',
              AppColors.forest700,
              null as VoidCallback?,
            ),
            (
              'Saldo Dompet',
              formatRupiah(s.walletBalance),
              'Sudah cair: ${formatRupiah(s.totalWithdrawn)}',
              AppColors.orange600,
              () => context.push('/umkm/wallet'),
            ),
          ];

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: [
              ShCard(
                soft: true,
                child: Row(
                  children: [
                    const IconBox(icon: Icons.analytics_outlined, bg: AppColors.forest700, fg: AppColors.white, size: 42),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(storeName, style: AppText.bodySm.w700),
                          Text(
                            '${isDemo ? 'Mode Demo' : 'Data Live'} · ${s.totalProducts} menu · '
                            'Rating ${s.averageRating} (${s.reviewCount} ulasan)',
                            style: AppText.caption,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (s.pendingAccUmkm > 0) ...[
                const SizedBox(height: 12),
                ShCard(
                  padding: const EdgeInsets.all(14),
                  onTap: () => context.go('/umkm/distributions'),
                  child: Row(
                    children: [
                      const IconBox(
                        icon: Icons.receipt_long_rounded,
                        bg: AppColors.warningBg,
                        fg: AppColors.warning,
                        size: 40,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${s.pendingAccUmkm} Pembayaran Menunggu ACC Anda', style: AppText.bodySm.w700),
                            Text('Cek bukti transfer agar saldo segera masuk dompet.', style: AppText.micro.secondary),
                          ],
                        ),
                      ),
                      Text('Periksa →', style: AppText.caption.w700.forest),
                    ],
                  ),
                ),
              ],
              if (s.lowStockProducts > 0) ...[
                const SizedBox(height: 10),
                ShCard(
                  padding: const EdgeInsets.all(14),
                  onTap: () => context.push('/umkm/availability'),
                  child: Row(
                    children: [
                      const IconBox(
                        icon: Icons.inventory_2_outlined,
                        bg: AppColors.infoBg,
                        fg: AppColors.info,
                        size: 40,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${s.lowStockProducts} Menu Stok Menipis (≤ 5 Porsi)', style: AppText.bodySm.w700),
                            Text('Perbarui kuota harian agar transaksi tetap lancar.', style: AppText.micro.secondary),
                          ],
                        ),
                      ),
                      Text('Atur Stok →', style: AppText.caption.w700.forest),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final k in kpis)
                    SizedBox(
                      width: cardW,
                      child: ShCard(
                        padding: const EdgeInsets.all(14),
                        onTap: k.$5,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(k.$1, style: AppText.micro.muted, maxLines: 1, overflow: TextOverflow.ellipsis),
                            const SizedBox(height: 6),
                            Text(
                              k.$2,
                              style: AppText.title.copyWith(color: k.$4).num,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Text(k.$3, style: AppText.micro.secondary, maxLines: 1, overflow: TextOverflow.ellipsis),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              ShCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Tren Pembelian 7 Hari Terakhir', style: AppText.cardTitle),
                    const SizedBox(height: 4),
                    Text('Nilai transaksi dan jumlah pesanan harian toko Anda.', style: AppText.caption),
                    const SizedBox(height: 16),
                    if (s.dailyTrend.isEmpty)
                      Text('Belum ada data tren harian.', style: AppText.caption)
                    else
                      SizedBox(
                        height: 132,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            for (final p in s.dailyTrend)
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 4),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      Text(
                                        p.orders > 0 ? '${p.orders}x' : '-',
                                        style: AppText.micro.num.withColor(
                                          p.orders > 0 ? AppColors.forest700 : AppColors.textMuted,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Flexible(
                                        child: FractionallySizedBox(
                                          heightFactor: maxTrendRev <= 0
                                              ? 0.08
                                              : max(0.08, (p.revenue / maxTrendRev).clamp(0.08, 1.0)),
                                          child: Container(
                                            width: double.infinity,
                                            decoration: BoxDecoration(
                                              color: p.revenue > 0 ? AppColors.forest700 : AppColors.sage100,
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(p.label, style: AppText.micro.muted.num),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              ShCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Funnel Pembelian Toko', style: AppText.cardTitle),
                    const SizedBox(height: 4),
                    Text(
                      'Konversi dari dilihat hingga selesai tersalurkan (${s.conversionRate}%).',
                      style: AppText.caption,
                    ),
                    const SizedBox(height: 14),
                    _UmkmBar(label: '1. Produk Dilihat', count: s.productViews, maxCount: funnelBase),
                    _UmkmBar(label: '2. Masuk Keranjang', count: s.addToCartCount, maxCount: funnelBase),
                    _UmkmBar(label: '3. Pesanan Masuk', count: s.totalOrders, maxCount: funnelBase),
                    _UmkmBar(label: '4. Pembayaran Lunas', count: s.paidOrders, maxCount: funnelBase),
                    _UmkmBar(
                      label: '5. Selesai Tersalurkan',
                      count: s.completedOrders,
                      maxCount: funnelBase,
                      highlight: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              ShCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Produk Terlaris', style: AppText.cardTitle),
                    const SizedBox(height: 8),
                    if (s.topProducts.isEmpty)
                      Text('Belum ada pembelian produk di toko Anda.', style: AppText.caption)
                    else
                      for (var i = 0; i < s.topProducts.length; i++) ...[
                        () {
                          final p = s.topProducts[i];
                          final maxP = max(1, s.topProducts.first.portions);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text('${i + 1}. ${p.name}', style: AppText.bodySm.w700),
                                    ),
                                    Text(
                                      '${p.portions} porsi · ${formatRupiah(p.revenue)}',
                                      style: AppText.caption.w700.forest.num,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(99),
                                  child: LinearProgressIndicator(
                                    value: (p.portions / maxP).clamp(0.0, 1.0),
                                    minHeight: 7,
                                    backgroundColor: AppColors.sage100,
                                    valueColor: const AlwaysStoppedAnimation(AppColors.forest700),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }(),
                      ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              ShCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Ringkasan Status & Kurir', style: AppText.cardTitle),
                    const Divider(height: 20),
                    if (s.ordersByStatus.isEmpty && s.ordersByCourier.isEmpty)
                      Text('Belum ada transaksi.', style: AppText.caption)
                    else ...[
                      for (final e in s.ordersByStatus.entries)
                        KvRow(label: 'Status ${e.key}', value: '${e.value} pesanan'),
                      for (final e in s.ordersByCourier.entries)
                        KvRow(
                          label: 'Kurir ${e.key}',
                          value: '${e.value} pesanan',
                          last: e.key == s.ordersByCourier.keys.last,
                        ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _UmkmBar extends StatelessWidget {
  const _UmkmBar({
    required this.label,
    required this.count,
    required this.maxCount,
    this.highlight = false,
  });

  final String label;
  final int count;
  final int maxCount;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final ratio = maxCount <= 0 ? 0.0 : (count / maxCount).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: AppText.caption.w600)),
              Text(
                '$count (${(ratio * 100).toStringAsFixed(1)}%)',
                style: AppText.micro.w700.num.withColor(highlight ? AppColors.orange600 : AppColors.forest700),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              backgroundColor: AppColors.sage100,
              valueColor: AlwaysStoppedAnimation(highlight ? AppColors.orange500 : AppColors.forest700),
            ),
          ),
        ],
      ),
    );
  }
}
