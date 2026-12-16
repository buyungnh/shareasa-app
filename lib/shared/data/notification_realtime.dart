import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/services/providers.dart';
import '../../features/auth/state/auth_controller.dart';
import '../state/in_app_alerts.dart';
import 'sync_service.dart';

/// Langganan Realtime ke baris baru di `notifications` milik akun yang login (RLS
/// membatasi ke `user_id` sendiri). Setiap notifikasi baru:
/// 1) memuat ulang data dari server (daftar notifikasi & status ikut terbaru);
/// 2) memunculkan pop-up di dalam aplikasi (mis. "PESANAN BARU" untuk UMKM), atau
///    notifikasi sistem bila aplikasi sedang di latar belakang.
///
/// Notifikasi kategori `Chat` tidak dimunculkan di sini: pesan chat ditangani
/// [chatRealtimeProvider] yang tahu ruang chat mana yang sedang dibuka.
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
          final category = (row['kategori'] as String?) ?? '';
          if (category == 'Chat') return;
          final title = (row['judul'] as String?)?.trim();
          deliverAlert(
            ref,
            alertFromNotification(
              id: '${row['id'] ?? DateTime.now().microsecondsSinceEpoch}',
              category: category,
              title: title == null || title.isEmpty ? 'Shareasa' : title,
              body: (row['ringkasan'] as String?) ?? (row['isi'] as String?) ?? '',
              route: row['rute_tujuan'] as String?,
              role: ref.read(authControllerProvider).role,
            ),
          );
        },
      )
      .subscribe();
  ref.onDispose(() => client.removeChannel(channel));
});
