import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/services/providers.dart';
import '../../features/auth/state/auth_controller.dart';
import '../models/models.dart';
import '../state/app_store.dart';
import 'sync_service.dart';

/// Status Online/Offline vendor UMKM secara langsung:
/// - Semua pengguna: langganan Realtime perubahan `umkm.is_online` / `terakhir_aktif`
///   sehingga lencana 🟢 Online / ⚪ Offline ikut berubah tanpa muat ulang.
/// - Akun UMKM yang tokonya Online: kirim tanda aktif tiap [heartbeat] selama aplikasi
///   terbuka. Bila aplikasi ditutup, toko otomatis tampil Offline setelah
///   [Umkm.activeWindow] tanpa tanda aktif.
final presenceRealtimeProvider = Provider<void>((ref) {
  final client = ref.watch(supabaseClientProvider);
  final enabled = ref.watch(syncEnabledProvider);
  if (client == null || !enabled) return;

  final channel = client
      .channel('shareasa-umkm-presence')
      .onPostgresChanges(
        event: PostgresChangeEvent.update,
        schema: 'public',
        table: 'umkm',
        callback: (payload) {
          final row = payload.newRecord;
          final id = row['id'] as String?;
          if (id == null) return;
          ref.read(appStoreProvider.notifier).updateUmkmPresence(
                id,
                isOnline: row['is_online'] == true,
                lastActiveAt: DateTime.tryParse('${row['terakhir_aktif'] ?? ''}')?.toLocal(),
              );
        },
      )
      .subscribe();
  ref.onDispose(() => client.removeChannel(channel));
});

/// Jeda tanda aktif dari aplikasi penjual (harus < [Umkm.activeWindow]).
const heartbeat = Duration(minutes: 1);

final storeHeartbeatProvider = Provider<void>((ref) {
  final enabled = ref.watch(syncEnabledProvider);
  final isUmkm = ref.watch(authControllerProvider.select((a) => a.isLoggedIn && !a.isDemo && a.role == AppRole.umkm));
  if (!enabled || !isUmkm) return;

  void beat() {
    final store = ref.read(appStoreProvider.notifier);
    if (store.myStore?.isOnline ?? false) store.touchStoreActive();
  }

  // Tanda aktif pertama setelah data toko termuat, lalu berkala.
  final first = Timer(const Duration(seconds: 5), beat);
  final timer = Timer.periodic(heartbeat, (_) => beat());
  ref.onDispose(() {
    first.cancel();
    timer.cancel();
  });
});
