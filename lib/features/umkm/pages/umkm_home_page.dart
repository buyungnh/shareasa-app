import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/state/in_app_alerts.dart';
import '../../../shared/widgets/cards.dart';
import '../../../shared/widgets/nav_buttons.dart';
import '../../../shared/widgets/online_badge.dart';
import '../../../shared/widgets/status.dart';

/// UMKM-01 — Dasbor UMKM (kalender mingguan, KPI, aksi cepat, permintaan masuk).
class UmkmHomePage extends ConsumerStatefulWidget {
  const UmkmHomePage({super.key});

  @override
  ConsumerState<UmkmHomePage> createState() => _UmkmHomePageState();
}

class _UmkmHomePageState extends ConsumerState<UmkmHomePage> {
  late DateTime _selected = DateUtils.dateOnly(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appStoreProvider);
    final prof = data.profileOf(AppRole.umkm);
    final myId = data.myUmkmId;
    final mine = data.productsOfUmkm(myId);
    final totalStock = mine.fold<int>(0, (s, p) => s + (p.isAvailable ? p.stockAvailable : 0));
    final incoming = data.requests.where((r) => r.umkmId == myId && r.status == RequestStatus.submitted).toList();
    final pendingAcc = data.pendingPaymentAccFor(myId);
    final activeDist = data.donations.where((d) => d.umkmId == myId && d.status != DonationStatus.completed).firstOrNull;
    final today = DateUtils.dateOnly(DateTime.now());
    final monday = today.subtract(Duration(days: today.weekday - 1));

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.bgApp,
        body: ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            HeroForest(
              padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 8, 16, 24),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const StatusBadge('Mitra UMKM Aktif', tone: BadgeTone.white),
                        const SizedBox(height: 8),
                        Text(prof.storeName.isEmpty ? prof.name : prof.storeName, style: AppText.title.white),
                        Text(
                          [prof.openHours, prof.city].where((e) => e.isNotEmpty).join(' · '),
                          style: AppText.caption.copyWith(color: const Color(0xCCFFFFFF)),
                        ),
                      ],
                    ),
                  ),
                  const ChatInboxButton(glass: true),
                  const SizedBox(width: 8),
                  const NotificationBellButton(glass: true),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const StoreOnlineSwitch(),
                  if (pendingAcc.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    ShCard(
                      padding: const EdgeInsets.all(14),
                      onTap: () => pendingAcc.length == 1
                          ? context.push('/umkm/distributions/${pendingAcc.first.id}/status')
                          : context.go('/umkm/distributions'),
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
                                  '${pendingAcc.length} Bukti Bayar Perlu ACC Anda',
                                  style: AppText.bodySm.w700,
                                ),
                                Text(
                                  'Segera cek bukti bayar & ACC tanpa menunggu Admin.',
                                  style: AppText.micro.secondary,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text('ACC →', style: AppText.caption.w700.forest),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  _WalletShortcut(data: data, umkmId: myId),
                  const SizedBox(height: 10),
                  _AnalyticsShortcut(data: data, umkmId: myId),
                  const SizedBox(height: 12),
                  _OrderInbox(data: data),
                  const SizedBox(height: 16),
                  WeekStrip(
                    start: monday,
                    selected: _selected,
                    onSelect: (d) => setState(() => _selected = d),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => context.push('/umkm/availability'),
                          child: KpiCard(
                            label: 'Stok Tersedia',
                            value: '$totalStock Porsi',
                            hint: '${mine.length} menu terdaftar',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => context.go('/umkm/requests'),
                          child: KpiCard(
                            label: 'Permintaan Masuk',
                            value: '${incoming.length} Baru',
                            hint: 'Menunggu konfirmasi',
                            valueColor: AppColors.orange600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: QuickTile(
                          icon: Icons.add_rounded,
                          label: 'Tambah Produk',
                          bg: AppColors.tileMint,
                          onTap: () => context.push('/umkm/products/add'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: QuickTile(
                          icon: Icons.inventory_2_outlined,
                          iconColor: AppColors.orange600,
                          label: 'Atur Stok',
                          bg: AppColors.tileAmber,
                          onTap: () => context.push('/umkm/availability'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: QuickTile(
                          icon: Icons.analytics_outlined,
                          iconColor: AppColors.forest700,
                          label: 'Analitik',
                          bg: AppColors.tileMint,
                          onTap: () => context.push('/umkm/analytics'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: QuickTile(
                          icon: Icons.account_balance_wallet_outlined,
                          iconColor: const Color(0xFFC24155),
                          label: 'Pencairan Dana',
                          bg: AppColors.tileRose,
                          onTap: () => context.push('/umkm/wallet'),
                        ),
                      ),
                    ],
                  ),
                  if (incoming.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    SectionHeader(
                      title: 'Perlu Konfirmasi (${incoming.length})',
                      linkLabel: 'Lihat Semua',
                      onLink: () => context.go('/umkm/requests'),
                    ),
                    for (final r in incoming.take(2)) ...[
                      RequestRow(
                        request: r,
                        showBeneficiary: true,
                        onTap: () => context.push('/umkm/requests/${r.id}'),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ],
                  if (activeDist != null) ...[
                    const SizedBox(height: 16),
                    ShCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Distribusi Donatur Aktif',
                                  style: AppText.caption.w700.withColor(AppColors.textPrimary),
                                ),
                              ),
                              donationBadge(activeDist.status),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(activeDist.foodName, style: AppText.cardTitle),
                          const SizedBox(height: 4),
                          Text('Donatur: ${activeDist.donorName} · ${activeDist.portions} porsi', style: AppText.caption),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: ShButton(
                                  label: 'Kelola Status',
                                  variant: ShButtonVariant.sage,
                                  small: true,
                                  block: true,
                                  onPressed: () => context.push('/umkm/distributions/${activeDist.id}/status'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              ShButton(
                                label: 'Chat Donatur',
                                icon: Icons.chat_bubble_outline_rounded,
                                variant: ShButtonVariant.secondary,
                                small: true,
                                onPressed: () => context.push('/chat/${activeDist.id}'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// `.week-strip` — pemilih 7 hari.
class WeekStrip extends StatelessWidget {
  const WeekStrip({super.key, required this.start, required this.selected, required this.onSelect});

  final DateTime start;
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;

  static const _days = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: Builder(builder: (context) {
                final day = start.add(Duration(days: i));
                final active = DateUtils.isSameDay(day, selected);
                return InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  onTap: () => onSelect(day),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                    child: Column(
                      children: [
                        Text(_days[i], style: AppText.micro.secondary),
                        const SizedBox(height: 4),
                        Container(
                          width: 30,
                          height: 30,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: active ? AppColors.forest700 : Colors.transparent,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '${day.day}',
                            style: AppText.bodySm.w700.num.copyWith(
                              color: active ? AppColors.white : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
        ],
      ),
    );
  }
}

/// Ringkasan dompet & pencairan di beranda UMKM → halaman Dompet & Pencairan Dana.
class _WalletShortcut extends StatelessWidget {
  const _WalletShortcut({required this.data, required this.umkmId});
  final AppData data;
  final String umkmId;

  @override
  Widget build(BuildContext context) {
    final balance = data.walletBalance(umkmId);
    final withdrawn = data.walletTransferred(umkmId);
    return ShCard(
      padding: const EdgeInsets.all(12),
      child: InkWell(
        onTap: () => context.push('/umkm/wallet'),
        child: Row(
          children: [
            const IconBox(icon: Icons.account_balance_wallet_outlined, size: 36, iconSize: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Saldo Rekening Shareasa', style: AppText.label),
                  const SizedBox(height: 2),
                  Text(
                    '${formatRupiah(balance)} · sudah dicairkan ${formatRupiah(withdrawn)}',
                    style: AppText.caption,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ShButton(
              label: 'Cairkan',
              variant: ShButtonVariant.sage,
              small: true,
              onPressed: () => context.push('/umkm/wallet'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ringkasan analitik pembelian di beranda UMKM → halaman Analitik UMKM.
class _AnalyticsShortcut extends StatelessWidget {
  const _AnalyticsShortcut({required this.data, required this.umkmId});
  final AppData data;
  final String umkmId;

  @override
  Widget build(BuildContext context) {
    final s = data.effectiveUmkmAnalytics(umkmId);
    return ShCard(
      padding: const EdgeInsets.all(12),
      child: InkWell(
        onTap: () => context.push('/umkm/analytics'),
        child: Row(
          children: [
            const IconBox(
              icon: Icons.analytics_outlined,
              bg: AppColors.tileAmber,
              fg: AppColors.orange600,
              size: 36,
              iconSize: 18,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Dasbor Analitik Toko', style: AppText.label),
                  const SizedBox(height: 2),
                  Text(
                    'Omzet ${formatRupiah(s.totalGmv)} · ${s.totalOrders} pembelian · ${s.totalPortions} porsi',
                    style: AppText.caption,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text('Lihat →', style: AppText.caption.w700.forest),
          ],
        ),
      ),
    );
  }
}

/// Kotak "Pesanan Masuk" di dasbor: notifikasi order baru yang belum dibaca.
class _OrderInbox extends ConsumerWidget {
  const _OrderInbox({required this.data});
  final AppData data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = data.notifications
        .where((n) => n.role == AppRole.umkm && orderCategories.contains(n.category))
        .toList();
    final unread = orders.where((n) => !n.read).toList();
    final shown = (unread.isNotEmpty ? unread : orders).take(3).toList();

    return ShCard(
      key: const ValueKey('umkm-order-inbox'),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const IconBox(
                icon: Icons.receipt_long_rounded,
                bg: AppColors.tileAmber,
                fg: AppColors.orange600,
                size: 36,
                iconSize: 18,
              ),
              const SizedBox(width: 10),
              Expanded(child: Text('Pesanan Masuk', style: AppText.label)),
              if (unread.isNotEmpty)
                StatusBadge('${unread.length} Baru', tone: BadgeTone.orange)
              else
                Text('Tidak ada yang baru', style: AppText.micro.muted),
            ],
          ),
          if (shown.isEmpty) ...[
            const SizedBox(height: 8),
            Text('Notifikasi pesanan baru dari donatur & penerima akan muncul di sini.', style: AppText.caption),
          ] else
            for (final n in shown) ...[
              const Divider(height: 16),
              InkWell(
                onTap: () {
                  ref.read(appStoreProvider.notifier).markNotificationRead(n.id);
                  context.push(n.targetRoute ?? '/notifications/${n.id}');
                },
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: n.read ? Colors.transparent : AppColors.orange500,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(n.title, style: AppText.bodySm.w700, maxLines: 1, overflow: TextOverflow.ellipsis),
                          Text(n.preview, style: AppText.caption, maxLines: 2, overflow: TextOverflow.ellipsis),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(n.time, style: AppText.micro.muted),
                  ],
                ),
              ),
            ],
          if (orders.length > shown.length) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => context.push('/notifications'),
                child: Text('Lihat semua notifikasi', style: AppText.caption.w700.forest),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
