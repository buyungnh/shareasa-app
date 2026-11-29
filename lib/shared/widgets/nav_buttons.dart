import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/widgets.dart';
import '../../features/auth/state/auth_controller.dart';
import '../state/app_store.dart';

/// `Navigation.bellButton` — ke Pusat Notifikasi, titik oranye bila ada yang belum dibaca.
class NotificationBellButton extends ConsumerWidget {
  const NotificationBellButton({super.key, this.glass = false});
  final bool glass;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(authControllerProvider.select((a) => a.role));
    final count = ref.watch(appStoreProvider.select((s) => s.unreadNotifications(role)));
    return ShIconButton(
      icon: Icons.notifications_none_rounded,
      style: glass ? ShIconButtonStyle.glass : ShIconButtonStyle.plain,
      showDot: count > 0,
      tooltip: 'Notifikasi',
      onTap: () => context.push('/notifications'),
    );
  }
}

/// `Navigation.chatButton` — ke Kotak Chat transaksi.
class ChatInboxButton extends ConsumerWidget {
  const ChatInboxButton({super.key, this.glass = false});
  final bool glass;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(authControllerProvider.select((a) => a.role));
    final count = ref.watch(appStoreProvider.select((s) => s.unreadChats(role)));
    return ShIconButton(
      icon: Icons.chat_bubble_outline_rounded,
      style: glass ? ShIconButtonStyle.glass : ShIconButtonStyle.plain,
      showDot: count > 0,
      tooltip: 'Chat Transaksi',
      onTap: () => context.push('/chat'),
    );
  }
}
