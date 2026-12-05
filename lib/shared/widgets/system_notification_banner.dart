import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/system_notifications.dart';
import '../../core/widgets/widgets.dart';
import '../data/sync_service.dart';

/// Ajakan mengaktifkan notifikasi sistem (izin browser/Android). Hanya untuk akun asli
/// dengan data server; hilang bila izin sudah diberikan atau perangkat tidak mendukung.
class SystemNotificationBanner extends ConsumerStatefulWidget {
  const SystemNotificationBanner({super.key});

  @override
  ConsumerState<SystemNotificationBanner> createState() => _SystemNotificationBannerState();
}

class _SystemNotificationBannerState extends ConsumerState<SystemNotificationBanner> {
  SystemNotificationPermission? _status;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    if (!ref.read(syncEnabledProvider)) return;
    final s = await ref.read(systemNotificationsProvider).permission();
    if (mounted) setState(() => _status = s);
  }

  Future<void> _enable() async {
    final ok = await ref.read(systemNotificationsProvider).requestPermission();
    if (!mounted) return;
    showShToast(
      context,
      ok ? 'Notifikasi perangkat aktif.' : 'Izin notifikasi tidak diberikan.',
      ok ? ToastType.success : ToastType.warning,
    );
    await _check();
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    if (status == null ||
        status == SystemNotificationPermission.granted ||
        status == SystemNotificationPermission.unsupported) {
      return const SizedBox.shrink();
    }
    final denied = status == SystemNotificationPermission.denied;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: ShCard(
        soft: true,
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            const IconBox(icon: Icons.notifications_active_outlined),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                denied
                    ? 'Notifikasi perangkat diblokir. Izinkan lewat pengaturan situs/aplikasi agar info '
                        'donasi muncul walau sedang membuka aplikasi lain.'
                    : 'Aktifkan notifikasi perangkat agar info donasi, permintaan, dan pesan langsung muncul.',
                style: AppText.caption,
              ),
            ),
            if (!denied) ...[
              const SizedBox(width: 8),
              ShButton(label: 'Aktifkan', small: true, onPressed: _enable),
            ],
          ],
        ),
      ),
    );
  }
}
