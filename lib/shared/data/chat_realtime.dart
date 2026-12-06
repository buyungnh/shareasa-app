import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/services/providers.dart';
import '../../features/auth/state/auth_controller.dart';
import '../state/app_store.dart';
import 'sync_service.dart';

/// Menyimpan `remoteChatId` dari ruang chat yang sedang dibuka pengguna agar
/// pesan masuk tidak menaikkan badge belum dibaca secara keliru.
final activeRemoteChatIdProvider = NotifierProvider<ActiveRemoteChatIdNotifier, String?>(
  ActiveRemoteChatIdNotifier.new,
);

class ActiveRemoteChatIdNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void setActive(String? chatId) => state = chatId;
}

/// Langganan Supabase Realtime ke `chat_messages` dan `chats` untuk percakapan 3 pihak.
/// RLS Supabase otomatis membatasi event hanya ke percakapan yang melibatkan `auth.uid()`.
final chatRealtimeProvider = Provider<void>((ref) {
  final enabled = ref.watch(syncEnabledProvider);
  final uid = ref.watch(authControllerProvider.select((a) => a.userId));
  final role = ref.watch(authControllerProvider.select((a) => a.role));
  final client = ref.watch(supabaseClientProvider);
  if (!enabled || uid == null || client == null) return;

  final channel = client
      .channel('shareasa-chat-$uid')
      .onPostgresChanges(
        event: PostgresChangeEvent.insert,
        schema: 'public',
        table: 'chat_messages',
        callback: (payload) {
          final row = payload.newRecord;
          final activeId = ref.read(activeRemoteChatIdProvider);
          final handled = ref.read(appStoreProvider.notifier).handleRealtimeMessage(
                row,
                currentUid: uid,
                currentRole: role,
                activeRemoteChatId: activeId,
              );
          if (!handled) {
            ref.read(syncServiceProvider).refreshChatsOnly();
          } else {
            final cid = row['chat_id'] as String?;
            final senderId = row['pengirim_id'] as String?;
            if (cid != null && activeId == cid && senderId != null && senderId != uid) {
              ref.read(supabaseRepositoryProvider)?.markChatReadById(cid);
            }
          }
        },
      )
      .onPostgresChanges(
        event: PostgresChangeEvent.update,
        schema: 'public',
        table: 'chat_messages',
        callback: (payload) {
          ref.read(appStoreProvider.notifier).handleRealtimeMessageUpdate(payload.newRecord);
        },
      )
      .onPostgresChanges(
        event: PostgresChangeEvent.insert,
        schema: 'public',
        table: 'chats',
        callback: (_) {
          ref.read(syncServiceProvider).refreshChatsOnly();
        },
      )
      .subscribe();

  ref.onDispose(() => client.removeChannel(channel));
});
