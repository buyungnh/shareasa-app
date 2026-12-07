import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/widgets.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/widgets/not_found.dart';
import '../../../shared/widgets/system_notification_banner.dart';
import '../../auth/state/auth_controller.dart';

/// GEN-01 — Pusat Notifikasi (Semua / Belum Dibaca), disaring per peran.
class NotificationsPage extends ConsumerStatefulWidget {
  const NotificationsPage({super.key});

  @override
  ConsumerState<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends ConsumerState<NotificationsPage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(authControllerProvider.select((a) => a.role));
    final all = ref.watch(appStoreProvider.select((s) => s.notifications)).where((n) => n.role == role).toList();
    final unread = all.where((n) => !n.read).length;
    final items = _tab == 1 ? all.where((n) => !n.read).toList() : all;

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: ShTopBar(
        title: 'Notifikasi',
        actions: [
          if (unread > 0)
            ShTextLink(
              'Tandai Dibaca',
              style: AppText.caption,
              onTap: () {
                ref.read(appStoreProvider.notifier).markAllNotificationsRead(role);
                showShToast(context, 'Semua notifikasi ditandai sudah dibaca.', ToastType.success);
              },
            ),
        ],
      ),
      body: Column(
        children: [
          ShUnderlineTabs(
            labels: ['Semua (${all.length})', 'Belum Dibaca ($unread)'],
            index: _tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
          const SystemNotificationBanner(),
          Expanded(
            child: items.isEmpty
                ? SingleChildScrollView(
                    child: StateBox(
                      icon: Icons.notifications_none_rounded,
                      title: 'Belum Ada Notifikasi',
                      message: _tab == 1
                          ? 'Semua notifikasi Anda sudah dibaca.'
                          : 'Pembaruan donasi, permintaan, dan Fidyah akan tampil di sini.',
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, i) {
                      final n = items[i];
                      return ShCard(
                        padding: const EdgeInsets.all(12),
                        color: n.read ? null : AppColors.sage50,
                        borderColor: n.read ? null : AppColors.sage400,
                        onTap: () => context.push('/notifications/${n.id}'),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            IconBox(
                              icon: Icons.notifications_none_rounded,
                              bg: n.read ? AppColors.sage100 : AppColors.forest700,
                              fg: n.read ? AppColors.forest700 : AppColors.white,
                              iconSize: 18,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      // Label kategori mengecil di layar sempit agar jam tidak terdorong keluar.
                                      Flexible(
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerLeft,
                                          child: StatusBadge(n.category),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(n.time, style: AppText.micro.muted),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    n.title,
                                    style: AppText.bodySm.copyWith(
                                      fontWeight: n.read ? FontWeight.w600 : FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(n.preview, style: AppText.caption, maxLines: 2, overflow: TextOverflow.ellipsis),
                                ],
                              ),
                            ),
                            if (!n.read) ...[
                              const SizedBox(width: 8),
                              Container(
                                width: 9,
                                height: 9,
                                margin: const EdgeInsets.only(top: 4),
                                decoration: const BoxDecoration(color: AppColors.orange500, shape: BoxShape.circle),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// GEN-02 — Detail Notifikasi (ditandai dibaca saat dibuka).
class NotificationDetailPage extends ConsumerStatefulWidget {
  const NotificationDetailPage({super.key, required this.notificationId});
  final String notificationId;

  @override
  ConsumerState<NotificationDetailPage> createState() => _NotificationDetailPageState();
}

class _NotificationDetailPageState extends ConsumerState<NotificationDetailPage> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(appStoreProvider.notifier).markNotificationRead(widget.notificationId));
  }

  @override
  Widget build(BuildContext context) {
    final n = ref.watch(appStoreProvider.select((s) => s.notificationById(widget.notificationId)));
    if (n == null) {
      return const NotFoundScaffold(
        title: 'Detail Notifikasi',
        heading: 'Notifikasi Tidak Ditemukan',
        message: 'Notifikasi yang Anda cari mungkin telah dihapus.',
        actionLabel: 'Kembali',
        actionRoute: '/notifications',
      );
    }
    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Detail Notifikasi'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          ShCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    StatusBadge(n.category),
                    const Spacer(),
                    Text(n.time, style: AppText.caption),
                  ],
                ),
                const SizedBox(height: 12),
                Text(n.title, style: AppText.title),
                const Divider(height: 24),
                Text(n.body, style: AppText.body.secondary.copyWith(height: 1.65)),
                if (n.targetRoute != null) ...[
                  const SizedBox(height: 16),
                  ShButton(
                    label: 'Lihat Detail Terkait',
                    trailingIcon: Icons.arrow_forward_rounded,
                    block: true,
                    onPressed: () => context.push(n.targetRoute!),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
