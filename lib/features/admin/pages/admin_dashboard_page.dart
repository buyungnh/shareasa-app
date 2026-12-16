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
import '../../profile/pages/profile_pages.dart';

/// ADMIN-01 — Dasbor Analitik (Traffic, Konversi, AOV) & Ekspor Laporan.
class AdminDashboardPage extends ConsumerWidget {
  const AdminDashboardPage({super.key});

  String _buildCsvReport(AppData data, AdminAnalyticsSummary s) {
    final buf = StringBuffer()
      ..writeln('Metrik,Nilai')
      ..writeln('Traffic Page Views,${s.trafficViews}')
      ..writeln('Unique Sessions,${s.uniqueSessions}')
      ..writeln('Product Views,${s.productViews}')
      ..writeln('Add to Cart,${s.addToCartCount}')
      ..writeln('Checkout Starts,${s.checkoutStarts}')
      ..writeln('Completed Orders,${s.completedOrders}')
      ..writeln('Conversion Rate (%),${s.conversionRate}')
      ..writeln('Average Order Value (IDR),${s.aov}')
      ..writeln('Total GMV (IDR),${s.totalGmv}')
      ..writeln('Total Portions,${s.totalPortions}')
      ..writeln('')
      ..writeln('Kode Transaksi,Program,UMKM,Porsi,Total (IDR),Kurir,Resi,Metode,Status');
    for (final d in data.donations) {
      buf.writeln(
        '${d.id},"${d.foodName.replaceAll('"', '')}","${d.umkmName.replaceAll('"', '')}",${d.portions},${d.totalAmount},"${d.courier}","${d.trackingNumber}","${d.paymentMethod}",${d.status.name}',
      );
    }
    return buf.toString();
  }

  void _exportCsv(BuildContext context, AppData data, AdminAnalyticsSummary s) {
    final csv = _buildCsvReport(data, s);
    Clipboard.setData(ClipboardData(text: csv));
    showShModal<void>(
      context,
      title: 'Laporan Analitik & Transaksi (CSV)',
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
    final auth = ref.watch(authControllerProvider);
    final s = data.effectiveAnalytics();
    final localPendingPayments = data.donations
        .where((d) => d.paymentConfirmationStatus == PaymentConfirmationStatus.awaitingConfirmation)
        .length;
    final pendingPayments = s.pendingPayments > 0 ? s.pendingPayments : localPendingPayments;

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: ShTopBar(
        title: 'Dasbor Analitik Admin',
        back: false,
        dark: true,
        actions: [
          ShIconButton(
            icon: Icons.refresh_rounded,
            style: ShIconButtonStyle.glass,
            iconSize: 18,
            tooltip: 'Muat Ulang Data',
            onTap: () {
              ref.read(syncServiceProvider).refresh();
              showShToast(context, 'Data analitik diperbarui.', ToastType.success);
            },
          ),
          const SizedBox(width: 6),
          ShButton(
            label: 'Ekspor CSV',
            icon: Icons.download_rounded,
            variant: ShButtonVariant.accent,
            small: true,
            onPressed: () => _exportCsv(context, data, s),
          ),
          const SizedBox(width: 6),
          ShIconButton(
            icon: Icons.logout_rounded,
            style: ShIconButtonStyle.glass,
            iconSize: 18,
            tooltip: 'Keluar Admin',
            onTap: () => confirmLogout(context, ref),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final cols = constraints.maxWidth >= 900 ? 4 : 2;
          final kpis = [
            ('Traffic Kunjungan', formatNumber(s.trafficViews), '${s.uniqueSessions} sesi unik', AppColors.forest700),
            ('Conversion Rate', '${s.conversionRate}%', '${s.completedOrders} pesanan selesai', AppColors.orange600),
            ('Rata-rata Order (AOV)', formatRupiah(s.aov), '${s.totalPortions} porsi tersalurkan', AppColors.forest700),
            ('Total GMV', formatRupiah(s.totalGmv), '${s.totalProducts} produk · ${s.lowStockProducts} stok menipis', AppColors.orange600),
          ];

          final cardW = (constraints.maxWidth - 32 - 10 * (cols - 1)) / cols;

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: [
              ShCard(
                soft: true,
                child: Row(
                  children: [
                    const IconBox(icon: Icons.shield_outlined, bg: AppColors.forest700, fg: AppColors.white, size: 42),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            auth.isDemo ? 'Mode Admin Demo (Offline)' : 'Terhubung ke Supabase Live',
                            style: AppText.bodySm.w700,
                          ),
                          Text(
                            '${s.totalUmkm} Mitra UMKM · ${s.totalUsers} Pengguna · ${s.pendingReturns} Retur · $pendingPayments Bukti Bayar',
                            style: AppText.caption,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              ShCard(
                padding: const EdgeInsets.all(14),
                onTap: () => context.push('/admin/reports'),
                child: Row(
                  children: [
                    const IconBox(icon: Icons.flag_outlined, bg: AppColors.warningBg, fg: AppColors.warning),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Laporan Pengguna', style: AppText.bodySm.w700),
                          Text(
                            '${data.reports.where((r) => r.status.isOpen).length} laporan perlu ditindak · '
                            'Dana ditahan (escrow) ${formatRupiah(data.escrowHeldAmount())}',
                            style: AppText.caption,
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
                  ],
                ),
              ),
              if (pendingPayments > 0) ...[
                const SizedBox(height: 12),
                ShCard(
                  padding: const EdgeInsets.all(14),
                  onTap: () => context.go('/admin/orders'),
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
                            Text(
                              '$pendingPayments Bukti Pembayaran Menunggu Konfirmasi',
                              style: AppText.bodySm.w700,
                            ),
                            Text(
                              'Periksa struk pembayaran donatur dan konfirmasi Lunas / Tolak.',
                              style: AppText.micro.secondary,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text('Periksa →', style: AppText.caption.w700.forest),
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
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(k.$1, style: AppText.micro.muted, maxLines: 1, overflow: TextOverflow.ellipsis),
                            const SizedBox(height: 6),
                            Text(k.$2, style: AppText.title.copyWith(color: k.$4).num, maxLines: 1, overflow: TextOverflow.ellipsis),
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
                    Text('Funnel Konversi E-Commerce', style: AppText.cardTitle),
                    const SizedBox(height: 4),
                    Text('Perbandingan alur pengunjung hingga transaksi selesai.', style: AppText.caption),
                    const SizedBox(height: 14),
                    _FunnelBar(label: '1. Kunjungan Halaman (Traffic)', count: s.trafficViews, maxCount: s.trafficViews),
                    _FunnelBar(label: '2. Lihat Detail Produk', count: s.productViews, maxCount: s.trafficViews),
                    _FunnelBar(label: '3. Tambah ke Keranjang', count: s.addToCartCount, maxCount: s.trafficViews),
                    _FunnelBar(label: '4. Mulai Checkout', count: s.checkoutStarts, maxCount: s.trafficViews),
                    _FunnelBar(label: '5. Transaksi Selesai', count: s.completedOrders, maxCount: s.trafficViews, highlight: true),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              ShCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Ringkasan Metode Pembayaran & Status', style: AppText.cardTitle),
                    const Divider(height: 20),
                    for (final e in s.ordersByPayment.entries)
                      KvRow(label: 'Metode ${e.key}', value: '${e.value} transaksi'),
                    for (final e in s.ordersByStatus.entries)
                      KvRow(
                        label: 'Status ${e.key}',
                        value: '${e.value} pesanan',
                        last: e.key == s.ordersByStatus.keys.last,
                      ),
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

class _FunnelBar extends StatelessWidget {
  const _FunnelBar({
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
