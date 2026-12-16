import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/services/providers.dart';
import '../../features/auth/state/auth_controller.dart';
import '../state/app_store.dart';
import '../state/in_app_alerts.dart';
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
          final cid = row['chat_id'] as String?;
          final senderId = row['pengirim_id'] as String?;
          final fromOther = senderId != null && senderId != uid;
          if (!handled) {
            ref.read(syncServiceProvider).refreshChatsOnly().then((_) {
              if (fromOther) _alertIncoming(ref, row, activeId);
            });
          } else {
            if (cid != null && activeId == cid && fromOther) {
              ref.read(supabaseRepositoryProvider)?.markChatReadById(cid);
            }
            if (fromOther) _alertIncoming(ref, row, activeId);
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

/// Munculkan notifikasi pesan baru, kecuali pengguna sedang membuka ruang chat tersebut.
void _alertIncoming(Ref ref, Map<String, dynamic> row, String? activeRemoteId) {
  final cid = row['chat_id'] as String?;
  final thread = ref.read(appStoreProvider).chatByRemoteId(cid);
  final viewing = (cid != null && cid == ref.read(activeRemoteChatIdProvider)) ||
      (cid != null && cid == activeRemoteId) ||
      (thread != null && thread.id == ref.read(activeChatThreadIdProvider));
  if (viewing) return;
  final text = ((row['isi'] as String?) ?? '').trim();
  final msgId = '${row['id'] ?? DateTime.now().microsecondsSinceEpoch}';
  if (thread == null) {
    deliverAlert(
      ref,
      InAppAlert(
        id: 'chat-$msgId',
        kind: InAppAlertKind.chat,
        title: 'Pesan Baru',
        body: text.isEmpty ? 'Anda menerima pesan baru.' : text,
        route: '/chat',
        label: 'PESAN BARU',
      ),
    );
    return;
  }
  final msg = thread.messages.where((m) => m.id == msgId).firstOrNull;
  final sender = msg?.senderName ?? 'Pengguna Shareasa';
  deliverAlert(
    ref,
    InAppAlert(
      id: 'chat-$msgId',
      kind: InAppAlertKind.chat,
      title: 'Pesan Baru dari $sender',
      body: text.isEmpty ? (msg?.text ?? '') : text,
      route: '/chat/${thread.txId}?channel=${thread.channelType.dbValue}',
      label: 'PESAN BARU',
    ),
  );
}
