import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/state/app_store.dart';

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

/// UMKM — Analitik Penjualan: porsi terjual per hari, akumulasi per minggu & per bulan.
class UmkmAnalyticsPage extends ConsumerStatefulWidget {
  const UmkmAnalyticsPage({super.key});

  @override
  ConsumerState<UmkmAnalyticsPage> createState() => _UmkmAnalyticsPageState();
}

class _UmkmAnalyticsPageState extends ConsumerState<UmkmAnalyticsPage> {
  SalesPeriod _period = SalesPeriod.daily;
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appStoreProvider);
    final umkmId = data.myUmkmId;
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
    final totalPortions = buckets.fold<int>(0, (s, b) => s + b.portions);
    final totalRevenue = buckets.fold<int>(0, (s, b) => s + b.revenue);
    final totalOrders = buckets.fold<int>(0, (s, b) => s + b.orders);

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
      appBar: const ShTopBar(title: 'Analitik Penjualan'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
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
          const SizedBox(height: 16),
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
                KvRow(label: 'Total porsi ($periodLabel)', value: '$totalPortions Porsi'),
                KvRow(label: 'Total pesanan', value: '$totalOrders Pesanan'),
                KvRow(
                  label: 'Total pendapatan Anda',
                  value: formatRupiah(totalRevenue),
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
          const SizedBox(height: 12),
          Text(
            'Dihitung dari pesanan yang sudah dibayar (tidak termasuk yang dibatalkan). '
            'Pendapatan = bagian Anda setelah komisi Shareasa.',
            style: AppText.micro.muted,
          ),
        ],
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
