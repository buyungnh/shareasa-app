import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/data/sync_service.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../auth/state/auth_controller.dart';

enum SalesPeriod { daily, weekly, monthly }

/// Satu batang grafik: satu hari / minggu / bulan.
class SalesBucket {
  SalesBucket({required this.start, required this.end, required this.label, required this.longLabel});
  final DateTime start;

  /// Eksklusif.
  final DateTime end;
  final String label;
  final String longLabel;
  int portions = 0;
  int orders = 0;

  /// Bagian UMKM (setelah komisi Shareasa).
  int revenue = 0;

  bool contains(DateTime t) => !t.isBefore(start) && t.isBefore(end);
}

/// Rekap penjualan UMKM per hari (14 hari), per minggu (8 minggu), atau per bulan (6 bulan).
List<SalesBucket> buildSalesBuckets(AppData data, String umkmId, SalesPeriod period, {DateTime? now}) {
  final today = DateUtils.dateOnly(now ?? DateTime.now());
  final dayFmt = DateFormat('d MMM', 'id_ID');
  final buckets = <SalesBucket>[];
  switch (period) {
    case SalesPeriod.daily:
      for (var i = 13; i >= 0; i--) {
        final d = today.subtract(Duration(days: i));
        buckets.add(SalesBucket(
          start: d,
          end: d.add(const Duration(days: 1)),
          label: '${d.day}',
          longLabel: DateFormat('EEEE, d MMM yyyy', 'id_ID').format(d),
        ));
      }
    case SalesPeriod.weekly:
      final monday = today.subtract(Duration(days: today.weekday - 1));
      for (var i = 7; i >= 0; i--) {
        final s = monday.subtract(Duration(days: 7 * i));
        final e = s.add(const Duration(days: 7));
        buckets.add(SalesBucket(
          start: s,
          end: e,
          label: dayFmt.format(s),
          longLabel: 'Minggu ${dayFmt.format(s)} – ${dayFmt.format(e.subtract(const Duration(days: 1)))}',
        ));
      }
    case SalesPeriod.monthly:
      for (var i = 5; i >= 0; i--) {
        final s = DateTime(today.year, today.month - i);
        buckets.add(SalesBucket(
          start: s,
          end: DateTime(s.year, s.month + 1),
          label: DateFormat('MMM', 'id_ID').format(s),
          longLabel: DateFormat('MMMM yyyy', 'id_ID').format(s),
        ));
      }
  }
  for (final d in data.salesOf(umkmId)) {
    final t = parseDisplayDate(d.createdAt, now: now);
    if (t == null) continue;
    for (final b in buckets) {
      if (b.contains(t)) {
        b.portions += d.portions;
        b.orders += 1;
        b.revenue += data.splitOf(d).vendorShare;
        break;
      }
    }
  }
  return buckets;
}

/// UMKM — Analitik Penjualan & Performa Toko: periode harian/mingguan/bulanan, funnel, top produk, dan ekspor CSV.
class UmkmAnalyticsPage extends ConsumerStatefulWidget {
  const UmkmAnalyticsPage({super.key});

  @override
  ConsumerState<UmkmAnalyticsPage> createState() => _UmkmAnalyticsPageState();
}

class _UmkmAnalyticsPageState extends ConsumerState<UmkmAnalyticsPage> {
  SalesPeriod _period = SalesPeriod.daily;
  int? _selected;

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
  Widget build(BuildContext context) {
    final data = ref.watch(appStoreProvider);
    final isDemo = ref.watch(authControllerProvider.select((a) => a.isDemo));
    final umkmId = data.myUmkmId;
    final prof = data.profileOf(AppRole.umkm);
    final storeName = prof.storeName.isEmpty ? (data.umkmById(umkmId)?.name ?? prof.name) : prof.storeName;
    final s = data.effectiveUmkmAnalytics(umkmId);

    final buckets = buildSalesBuckets(data, umkmId, _period);
    final daily = _period == SalesPeriod.daily ? buckets : buildSalesBuckets(data, umkmId, SalesPeriod.daily);
    final weekly = _period == SalesPeriod.weekly ? buckets : buildSalesBuckets(data, umkmId, SalesPeriod.weekly);
    final monthly = _period == SalesPeriod.monthly ? buckets : buildSalesBuckets(data, umkmId, SalesPeriod.monthly);
    final today = daily.last;
    final yesterday = daily[daily.length - 2];
    final thisWeek = weekly.last;
    final thisMonth = monthly.last;

    final rangeStart = buckets.first.start;
    final rangeEnd = buckets.last.end;
    final topMenus = <String, int>{};
    for (final d in data.salesOf(umkmId)) {
      final t = parseDisplayDate(d.createdAt);
      if (t == null || t.isBefore(rangeStart) || !t.isBefore(rangeEnd)) continue;
      topMenus[d.foodName] = (topMenus[d.foodName] ?? 0) + d.portions;
    }
    final top = topMenus.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final periodPortions = buckets.fold<int>(0, (sum, b) => sum + b.portions);
    final periodRevenue = buckets.fold<int>(0, (sum, b) => sum + b.revenue);
    final periodOrders = buckets.fold<int>(0, (sum, b) => sum + b.orders);

    String delta() {
      final diff = today.portions - yesterday.portions;
      if (diff == 0) return 'Sama dengan kemarin';
      return '${diff > 0 ? '▲' : '▼'} ${diff.abs()} porsi vs kemarin';
    }

    final periodLabel = switch (_period) {
      SalesPeriod.daily => '14 hari terakhir',
      SalesPeriod.weekly => '8 minggu terakhir',
      SalesPeriod.monthly => '6 bulan terakhir',
    };

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: ShTopBar(
        title: 'Analitik Penjualan',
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
          final cols = constraints.maxWidth >= 720 ? 4 : 2;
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
              const SizedBox(height: 14),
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
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: KpiCard(
                      key: const ValueKey('kpi-today'),
                      label: 'Terjual Hari Ini',
                      value: '${today.portions} Porsi',
                      hint: delta(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: KpiCard(
                      label: 'Pendapatan Hari Ini',
                      value: formatRupiah(today.revenue),
                      hint: '${today.orders} pesanan',
                      valueColor: AppColors.orange600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: KpiCard(
                      key: const ValueKey('kpi-week'),
                      label: 'Minggu Ini',
                      value: '${thisWeek.portions} Porsi',
                      hint: formatRupiah(thisWeek.revenue),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: KpiCard(
                      key: const ValueKey('kpi-month'),
                      label: 'Bulan Ini',
                      value: '${thisMonth.portions} Porsi',
                      hint: formatRupiah(thisMonth.revenue),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ShSegmented(
                options: const ['Harian', 'Mingguan', 'Bulanan'],
                index: _period.index,
                onChanged: (i) => setState(() {
                  _period = SalesPeriod.values[i];
                  _selected = null;
                }),
              ),
              const SizedBox(height: 12),
              ShCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Porsi terjual · $periodLabel', style: AppText.cardTitle),
                    const SizedBox(height: 2),
                    Text(
                      _selected == null
                          ? 'Ketuk batang untuk melihat rinciannya.'
                          : '${buckets[_selected!].longLabel}: ${buckets[_selected!].portions} porsi · '
                              '${buckets[_selected!].orders} pesanan · ${formatRupiah(buckets[_selected!].revenue)}',
                      style: AppText.caption,
                    ),
                    const SizedBox(height: 12),
                    _BarChart(
                      buckets: buckets,
                      selected: _selected,
                      onSelect: (i) => setState(() => _selected = _selected == i ? null : i),
                    ),
                    const Divider(height: 24),
                    KvRow(label: 'Total porsi ($periodLabel)', value: '$periodPortions Porsi'),
                    KvRow(label: 'Total pesanan', value: '$periodOrders Pesanan'),
                    KvRow(
                      label: 'Total pendapatan Anda',
                      value: formatRupiah(periodRevenue),
                      valueStyle: AppText.label.forest,
                      last: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                switch (_period) {
                  SalesPeriod.daily => 'Rincian per Hari',
                  SalesPeriod.weekly => 'Akumulasi per Minggu',
                  SalesPeriod.monthly => 'Akumulasi per Bulan',
                },
                style: AppText.cardTitle,
              ),
              const SizedBox(height: 8),
              ShCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                child: Column(
                  children: [
                    for (final (i, b) in buckets.reversed.indexed)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                b.longLabel,
                                style: i == 0 ? AppText.label : AppText.caption.withColor(AppColors.textPrimary),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 64,
                              child: Text('${b.portions} porsi', style: AppText.caption, textAlign: TextAlign.right),
                            ),
                            SizedBox(
                              width: 96,
                              child: Text(
                                formatRupiah(b.revenue),
                                style: AppText.caption.w700.num,
                                textAlign: TextAlign.right,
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
              Text('Menu Terlaris · $periodLabel', style: AppText.cardTitle),
              const SizedBox(height: 8),
              if (top.isEmpty)
                Text('Belum ada penjualan pada periode ini.', style: AppText.caption)
              else
                ShCard(
                  child: Column(
                    children: [
                      for (final (i, e) in top.take(5).indexed)
                        KvRow(label: '${i + 1}. ${e.key}', value: '${e.value} porsi', last: i == min(top.length, 5) - 1),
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
              const SizedBox(height: 12),
              Text(
                'Dihitung dari pesanan yang sudah dibayar (tidak termasuk yang dibatalkan). '
                'Pendapatan = bagian Anda setelah komisi Shareasa.',
                style: AppText.micro.muted,
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Grafik batang satu seri (porsi), batang tipis dengan ujung membulat; ketuk untuk detail.
class _BarChart extends StatelessWidget {
  const _BarChart({required this.buckets, required this.selected, required this.onSelect});
  final List<SalesBucket> buckets;
  final int? selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final maxV = buckets.fold<int>(0, (m, b) => max(m, b.portions));
    const chartH = 140.0;
    final peak = maxV == 0 ? -1 : buckets.lastIndexWhere((b) => b.portions == maxV);
    return SizedBox(
      height: chartH + 40,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < buckets.length; i++)
            Expanded(
              child: Semantics(
                label: '${buckets[i].longLabel}: ${buckets[i].portions} porsi',
                button: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onSelect(i),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      SizedBox(
                        height: 16,
                        child: (i == selected || (selected == null && i == peak))
                            ? FittedBox(child: Text('${buckets[i].portions}', style: AppText.micro.w700))
                            : null,
                      ),
                      Container(
                        height: maxV == 0 ? 2 : max(2, chartH * buckets[i].portions / maxV),
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        constraints: const BoxConstraints(maxWidth: 22),
                        decoration: BoxDecoration(
                          color: selected == null || selected == i ? AppColors.forest700 : AppColors.sage100,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                        ),
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        height: 18,
                        child: FittedBox(
                          child: Text(
                            buckets[i].label,
                            style: AppText.micro.copyWith(
                              color: i == selected ? AppColors.textPrimary : AppColors.textMuted,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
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
