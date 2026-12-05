import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/services/providers.dart';
import '../../core/services/system_notifications.dart';
import '../../features/auth/state/auth_controller.dart';
import '../state/app_store.dart';
import 'sync_service.dart';

/// Langganan Realtime ke baris baru di `notifications` milik akun yang login (RLS
/// membatasi ke `user_id` sendiri). Setiap notifikasi baru:
/// 1) memuat ulang data dari server (daftar notifikasi & status ikut terbaru);
/// 2) menampilkan notifikasi sistem bila "Notifikasi Push" di Pengaturan menyala.
///
/// Aktif hanya untuk akun asli dengan data server (`syncEnabledProvider`).
/// Cukup di-`watch` dari akar aplikasi.
final notificationRealtimeProvider = Provider<void>((ref) {
  final enabled = ref.watch(syncEnabledProvider);
  final uid = ref.watch(authControllerProvider.select((a) => a.userId));
  final client = ref.watch(supabaseClientProvider);
  if (!enabled || uid == null || client == null) return;

  final channel = client
      .channel('notifikasi-$uid')
      .onPostgresChanges(
        event: PostgresChangeEvent.insert,
        schema: 'public',
        table: 'notifications',
        filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'user_id', value: uid),
        callback: (payload) {
          final row = payload.newRecord;
          ref.read(syncServiceProvider).refresh();
          if (!ref.read(appStoreProvider).settings.pushNotifications) return;
          final title = (row['judul'] as String?)?.trim();
          final body = (row['ringkasan'] as String?) ?? (row['isi'] as String?) ?? '';
          ref.read(systemNotificationsProvider).show(
                title == null || title.isEmpty ? 'Shareasa' : title,
                body,
              );
        },
      )
      .subscribe();
  ref.onDispose(() => client.removeChannel(channel));
});
