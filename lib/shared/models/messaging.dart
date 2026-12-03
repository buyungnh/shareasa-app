import 'app_role.dart';

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderRole,
    required this.senderName,
    required this.text,
    required this.time,
    this.read = false,
  });

  final String id;

  /// Hanya `donor` atau `umkm`.
  final AppRole senderRole;
  final String senderName;
  final String text;
  final String time;
  final bool read;

  ChatMessage markRead() => ChatMessage(
        id: id,
        senderRole: senderRole,
        senderName: senderName,
        text: text,
        time: time,
        read: true,
      );
}

/// Percakapan per transaksi antara Donatur & UMKM.
class ChatThread {
  const ChatThread({
    required this.id,
    required this.txId,
    required this.txType,
    required this.umkmId,
    required this.umkmName,
    required this.donorName,
    this.unreadForDonor = 0,
    this.unreadForUmkm = 0,
    this.messages = const [],
  });

  final String id;
  final String txId;

  /// `food` atau `fidyah`.
  final String txType;
  final String umkmId;
  final String umkmName;
  final String donorName;
  final int unreadForDonor;
  final int unreadForUmkm;
  final List<ChatMessage> messages;

  int unreadFor(AppRole role) => role == AppRole.umkm ? unreadForUmkm : unreadForDonor;

  ChatThread copyWith({
    int? unreadForDonor,
    int? unreadForUmkm,
    List<ChatMessage>? messages,
  }) =>
      ChatThread(
        id: id,
        txId: txId,
        txType: txType,
        umkmId: umkmId,
        umkmName: umkmName,
        donorName: donorName,
        unreadForDonor: unreadForDonor ?? this.unreadForDonor,
        unreadForUmkm: unreadForUmkm ?? this.unreadForUmkm,
        messages: messages ?? this.messages,
      );
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.role,
    required this.title,
    required this.preview,
    required this.body,
    required this.time,
    required this.category,
    this.read = false,
    this.targetRoute,
  });

  final String id;
  final AppRole role;
  final String title;
  final String preview;
  final String body;
  final String time;
  final String category;
  final bool read;

  /// Rute Flutter yang dibuka dari detail notifikasi.
  final String? targetRoute;

  AppNotification markRead() => AppNotification(
        id: id,
        role: role,
        title: title,
        preview: preview,
        body: body,
        time: time,
        category: category,
        read: true,
        targetRoute: targetRoute,
      );
}

class Faq {
  const Faq(this.question, this.answer);
  final String question;
  final String answer;
}
