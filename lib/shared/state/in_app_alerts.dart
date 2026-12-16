import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/notification_sound.dart';
import '../../core/services/system_notifications.dart';
import '../../features/auth/state/auth_controller.dart';
import '../data/sync_service.dart';
import '../models/models.dart';
import 'app_store.dart';

/// Jenis peringatan yang muncul sebagai pop-up di atas layar.
enum InAppAlertKind { order, chat, info }

/// Satu pop-up notifikasi (heads-up) di dalam aplikasi.
class InAppAlert {
  const InAppAlert({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    this.route,
    this.label,
  });

  final String id;
  final InAppAlertKind kind;
  final String title;
  final String body;

  /// Rute yang dibuka saat pop-up diketuk.
  final String? route;

  /// Label kecil di atas judul, mis. "PESANAN BARU" / "PESAN BARU".
  final String? label;
}

/// Pop-up yang sedang tampil (null = tidak ada). Pop-up baru menggantikan yang lama.
final inAppAlertProvider = NotifierProvider<InAppAlertNotifier, InAppAlert?>(InAppAlertNotifier.new);

class InAppAlertNotifier extends Notifier<InAppAlert?> {
  @override
  InAppAlert? build() => null;

  void show(InAppAlert alert) => state = alert;

  void dismiss([String? id]) {
    if (id == null || state?.id == id) state = null;
  }
}

/// Ruang chat (ID [ChatThread.id] lokal) yang sedang dibuka, agar pesan di ruang itu
/// tidak memunculkan notifikasi. Berlaku untuk akun asli maupun mode demo.
final activeChatThreadIdProvider = NotifierProvider<ActiveChatThreadIdNotifier, String?>(
  ActiveChatThreadIdNotifier.new,
);

class ActiveChatThreadIdNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void setActive(String? threadId) => state = threadId;
}

/// Kategori notifikasi server/lokal yang berarti "order baru masuk" untuk UMKM.
const orderCategories = {'Distribusi', 'Fidyah', 'Permintaan', 'Pesanan'};

InAppAlert alertFromNotification({
  required String id,
  required String category,
  required String title,
  required String body,
  String? route,
  AppRole? role,
}) {
  final isOrder = role == AppRole.umkm && orderCategories.contains(category);
  return InAppAlert(
    id: id,
    kind: isOrder ? InAppAlertKind.order : InAppAlertKind.info,
    title: title,
    body: body,
    route: route,
    label: isOrder ? 'PESANAN BARU' : category.toUpperCase(),
  );
}

/// Pop-up untuk pesan chat baru dari [thread].
InAppAlert alertFromChat(ChatThread thread, ChatMessage msg) {
  final sender = msg.senderName.trim().isEmpty ? thread.senderNameFor(msg.senderRole) : msg.senderName;
  return InAppAlert(
    id: 'chat-${msg.id}',
    kind: InAppAlertKind.chat,
    title: 'Pesan Baru dari $sender',
    body: msg.text,
    route: '/chat/${thread.txId}?channel=${thread.channelType.dbValue}',
    label: 'PESAN BARU',
  );
}

/// Sampaikan peringatan ke pengguna:
/// * aplikasi sedang dibuka → pop-up di dalam aplikasi;
/// * aplikasi di latar belakang / tab tersembunyi → notifikasi sistem (bila diizinkan
///   dan "Notifikasi Push" di Pengaturan menyala).
///
/// Pop-up hanya untuk **pesanan baru (UMKM)** dan **pesan chat**; notifikasi lain
/// ([InAppAlertKind.info]) cukup masuk daftar Notifikasi saat aplikasi dibuka.
void deliverAlert(Ref ref, InAppAlert alert) {
  final settings = ref.read(appStoreProvider).settings;
  final isOrder = alert.kind == InAppAlertKind.order;
  final lifecycle = WidgetsBinding.instance.lifecycleState;
  final foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
  if (foreground) {
    if (alert.kind != InAppAlertKind.info) ref.read(inAppAlertProvider.notifier).show(alert);
    if (settings.notificationSound) {
      unawaited(ref.read(notificationSoundProvider).playForKind(isOrder));
    }
    return;
  }
  if (!settings.pushNotifications) return;
  ref.read(systemNotificationsProvider).show(
        alert.title,
        alert.body,
        isOrder: isOrder,
        playSound: settings.notificationSound,
      );
}

/// Mode demo (tanpa server): pantau perubahan data lokal dan munculkan pop-up untuk
/// notifikasi baru (mis. pesanan baru UMKM) dan pesan chat baru dari pihak lain.
/// Akun asli memakai jalur Realtime (`notification_realtime.dart` & `chat_realtime.dart`).
final localAlertsProvider = Provider<void>((ref) {
  ref.listen<List<AppNotification>>(
    appStoreProvider.select((s) => s.notifications),
    (prev, next) {
      if (prev == null || ref.read(syncEnabledProvider)) return;
      final auth = ref.read(authControllerProvider);
      if (!auth.isLoggedIn) return;
      final known = {for (final n in prev) n.id};
      for (final n in next.reversed) {
        if (known.contains(n.id) || n.read || n.role != auth.role || n.category == 'Chat') continue;
        deliverAlert(
          ref,
          alertFromNotification(
            id: n.id,
            category: n.category,
            title: n.title,
            body: n.preview,
            route: n.targetRoute,
            role: auth.role,
          ),
        );
      }
    },
  );

  ref.listen<List<ChatThread>>(
    appStoreProvider.select((s) => s.chats),
    (prev, next) {
      if (prev == null || ref.read(syncEnabledProvider)) return;
      final auth = ref.read(authControllerProvider);
      if (!auth.isLoggedIn) return;
      final active = ref.read(activeChatThreadIdProvider);
      final known = {for (final c in prev) for (final m in c.messages) m.id};
      for (final thread in next) {
        if (thread.id == active || !thread.involves(auth.role)) continue;
        for (final m in thread.messages) {
          if (known.contains(m.id) || m.senderRole == auth.role) continue;
          deliverAlert(ref, alertFromChat(thread, m));
        }
      }
    },
  );
});
