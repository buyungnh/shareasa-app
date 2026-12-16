import 'app_role.dart';

/// Jenis kanal percakapan 3 pihak pada satu transaksi.
enum ChatChannelType {
  donorUmkm('donor_umkm', 'Donatur ↔ UMKM'),
  donorBeneficiary('donor_beneficiary', 'Donatur ↔ Penerima'),
  umkmBeneficiary('umkm_beneficiary', 'UMKM ↔ Penerima'),
  direct('direct', 'Chat Langsung');

  const ChatChannelType(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static ChatChannelType fromDb(String? value) => switch (value) {
        'donor_beneficiary' => ChatChannelType.donorBeneficiary,
        'umkm_beneficiary' => ChatChannelType.umkmBeneficiary,
        'direct' => ChatChannelType.direct,
        _ => ChatChannelType.donorUmkm,
      };
}

/// Ringkasan kontak pengguna terdaftar untuk memulai chat langsung.
class ChatContact {
  const ChatContact({
    required this.id,
    required this.name,
    required this.role,
    this.city = '',
    this.avatarUrl,
    this.umkmId,
    this.umkmName,
    this.isOnline = false,
    this.lastActiveAt,
  });

  final String id;
  final String name;
  final AppRole role;
  final String city;
  final String? avatarUrl;
  final String? umkmId;
  final String? umkmName;
  final bool isOnline;
  final DateTime? lastActiveAt;

  String get displayName =>
      role == AppRole.umkm && (umkmName?.isNotEmpty ?? false) ? umkmName! : name;
}

enum MessageDeliveryStatus { sending, sent, failed }

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderRole,
    required this.senderName,
    required this.text,
    required this.time,
    this.read = false,
    this.createdAt,
    this.status = MessageDeliveryStatus.sent,
    this.senderId,
    this.chatId,
  });

  final String id;

  /// Peran pengirim: `donor`, `umkm`, atau `beneficiary`.
  final AppRole senderRole;
  final String senderName;
  final String text;
  final String time;
  final bool read;
  final DateTime? createdAt;
  final MessageDeliveryStatus status;
  final String? senderId;
  final String? chatId;

  ChatMessage markRead() => copyWith(read: true);

  ChatMessage copyWith({
    String? id,
    bool? read,
    String? time,
    DateTime? createdAt,
    MessageDeliveryStatus? status,
    String? senderId,
    String? chatId,
  }) =>
      ChatMessage(
        id: id ?? this.id,
        senderRole: senderRole,
        senderName: senderName,
        text: text,
        time: time ?? this.time,
        read: read ?? this.read,
        createdAt: createdAt ?? this.createdAt,
        status: status ?? this.status,
        senderId: senderId ?? this.senderId,
        chatId: chatId ?? this.chatId,
      );
}

/// Percakapan per transaksi antara Donatur, UMKM, dan/atau Penerima.
class ChatThread {
  const ChatThread({
    required this.id,
    required this.txId,
    required this.txType,
    required this.umkmId,
    required this.umkmName,
    required this.donorName,
    this.beneficiaryName = '',
    this.channelType = ChatChannelType.donorUmkm,
    this.donorAvatarUrl,
    this.umkmAvatarUrl,
    this.beneficiaryAvatarUrl,
    this.foodName,
    this.txStatus,
    this.remoteChatId,
    this.requestId,
    this.unreadForDonor = 0,
    this.unreadForUmkm = 0,
    this.unreadForBeneficiary = 0,
    this.lastMessageAt,
    this.messages = const [],
    this.participantOneId,
    this.participantTwoId,
    this.participantOneName,
    this.participantTwoName,
    this.participantOneRole,
    this.participantTwoRole,
    this.participantOneAvatar,
    this.participantTwoAvatar,
  });

  final String id;
  final String txId;

  /// `food`, `fidyah`, `request`, atau `direct`.
  final String txType;
  final String umkmId;
  final String umkmName;
  final String donorName;
  final String beneficiaryName;
  final ChatChannelType channelType;
  final String? donorAvatarUrl;
  final String? umkmAvatarUrl;
  final String? beneficiaryAvatarUrl;
  final String? foodName;
  final String? txStatus;

  /// UUID baris `public.chats` di Supabase (null pada mode demo).
  final String? remoteChatId;

  /// Kode permintaan (`REQ-...`) jika berasal dari permintaan penerima.
  final String? requestId;
  final int unreadForDonor;
  final int unreadForUmkm;
  final int unreadForBeneficiary;
  final DateTime? lastMessageAt;
  final List<ChatMessage> messages;

  final String? participantOneId;
  final String? participantTwoId;
  final String? participantOneName;
  final String? participantTwoName;
  final AppRole? participantOneRole;
  final AppRole? participantTwoRole;
  final String? participantOneAvatar;
  final String? participantTwoAvatar;

  bool get isDirect => txType == 'direct';

  int unreadFor(AppRole role) => switch (role) {
        AppRole.umkm => unreadForUmkm,
        AppRole.beneficiary => unreadForBeneficiary,
        AppRole.donor => unreadForDonor,
        AppRole.admin => 0,
      };

  /// Apakah pengguna dengan peran [viewer] terlibat dalam kanal percakapan ini.
  bool involves(AppRole viewer) => switch (channelType) {
        ChatChannelType.donorUmkm => viewer == AppRole.donor || viewer == AppRole.umkm,
        ChatChannelType.donorBeneficiary => viewer == AppRole.donor || viewer == AppRole.beneficiary,
        ChatChannelType.umkmBeneficiary => viewer == AppRole.umkm || viewer == AppRole.beneficiary,
        ChatChannelType.direct => true,
      };

  /// Identitas lawan bicara yang ditampilkan ke [viewer].
  ({String name, AppRole role, String? avatarUrl}) counterpartFor(AppRole viewer, {String? currentUid}) {
    if (channelType == ChatChannelType.direct ||
        (currentUid != null &&
            participantOneId != null &&
            participantTwoId != null &&
            participantOneRole == participantTwoRole)) {
      if (currentUid != null && participantOneId == currentUid) {
        return (
          name: (participantTwoName?.isNotEmpty ?? false) ? participantTwoName! : 'Pengguna Shareasa',
          role: participantTwoRole ?? viewer,
          avatarUrl: participantTwoAvatar,
        );
      }
      if (currentUid != null && participantTwoId == currentUid) {
        return (
          name: (participantOneName?.isNotEmpty ?? false) ? participantOneName! : 'Pengguna Shareasa',
          role: participantOneRole ?? viewer,
          avatarUrl: participantOneAvatar,
        );
      }
    }
    final benName = beneficiaryName.isNotEmpty ? beneficiaryName : 'Penerima Manfaat';
    return switch (channelType) {
      ChatChannelType.donorUmkm => viewer == AppRole.umkm
          ? (name: donorName, role: AppRole.donor, avatarUrl: donorAvatarUrl)
          : (name: umkmName, role: AppRole.umkm, avatarUrl: umkmAvatarUrl),
      ChatChannelType.donorBeneficiary => viewer == AppRole.beneficiary
          ? (name: donorName, role: AppRole.donor, avatarUrl: donorAvatarUrl)
          : (name: benName, role: AppRole.beneficiary, avatarUrl: beneficiaryAvatarUrl),
      ChatChannelType.umkmBeneficiary => viewer == AppRole.umkm
          ? (name: benName, role: AppRole.beneficiary, avatarUrl: beneficiaryAvatarUrl)
          : (name: umkmName, role: AppRole.umkm, avatarUrl: umkmAvatarUrl),
      ChatChannelType.direct => (
          name: (participantTwoName?.isNotEmpty ?? false) ? participantTwoName! : 'Pengguna Shareasa',
          role: participantTwoRole ?? viewer,
          avatarUrl: participantTwoAvatar,
        ),
    };
  }

  /// Nama pengirim berdasarkan peran di percakapan ini.
  String senderNameFor(AppRole sender) => switch (sender) {
        AppRole.umkm => umkmName,
        AppRole.beneficiary => beneficiaryName.isNotEmpty ? beneficiaryName : 'Penerima Manfaat',
        AppRole.donor => donorName,
        AppRole.admin => 'Admin Shareasa',
      };

  /// URL avatar pengirim berdasarkan peran di percakapan ini.
  String? avatarFor(AppRole role) => switch (role) {
        AppRole.umkm => umkmAvatarUrl,
        AppRole.beneficiary => beneficiaryAvatarUrl,
        AppRole.donor => donorAvatarUrl,
        AppRole.admin => null,
      };

  ChatThread copyWith({
    String? id,
    String? remoteChatId,
    String? umkmName,
    String? donorName,
    String? beneficiaryName,
    String? donorAvatarUrl,
    String? umkmAvatarUrl,
    String? beneficiaryAvatarUrl,
    String? foodName,
    String? txStatus,
    String? requestId,
    int? unreadForDonor,
    int? unreadForUmkm,
    int? unreadForBeneficiary,
    DateTime? lastMessageAt,
    List<ChatMessage>? messages,
  }) =>
      ChatThread(
        id: id ?? this.id,
        txId: txId,
        txType: txType,
        umkmId: umkmId,
        umkmName: umkmName ?? this.umkmName,
        donorName: donorName ?? this.donorName,
        beneficiaryName: beneficiaryName ?? this.beneficiaryName,
        channelType: channelType,
        donorAvatarUrl: donorAvatarUrl ?? this.donorAvatarUrl,
        umkmAvatarUrl: umkmAvatarUrl ?? this.umkmAvatarUrl,
        beneficiaryAvatarUrl: beneficiaryAvatarUrl ?? this.beneficiaryAvatarUrl,
        foodName: foodName ?? this.foodName,
        txStatus: txStatus ?? this.txStatus,
        remoteChatId: remoteChatId ?? this.remoteChatId,
        requestId: requestId ?? this.requestId,
        unreadForDonor: unreadForDonor ?? this.unreadForDonor,
        unreadForUmkm: unreadForUmkm ?? this.unreadForUmkm,
        unreadForBeneficiary: unreadForBeneficiary ?? this.unreadForBeneficiary,
        lastMessageAt: lastMessageAt ?? this.lastMessageAt,
        messages: messages ?? this.messages,
        participantOneId: participantOneId,
        participantTwoId: participantTwoId,
        participantOneName: participantOneName,
        participantTwoName: participantTwoName,
        participantOneRole: participantOneRole,
        participantTwoRole: participantTwoRole,
        participantOneAvatar: participantOneAvatar,
        participantTwoAvatar: participantTwoAvatar,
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
  const Faq(this.question, this.answer, [this.roles = const {}]);
  final String question;
  final String answer;

  /// Peran yang relevan. Kosong = pertanyaan umum (tampil untuk semua peran).
  final Set<AppRole> roles;

  bool isFor(AppRole role) => roles.isEmpty || roles.contains(role);
}
