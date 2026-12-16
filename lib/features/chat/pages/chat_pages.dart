import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/data/chat_realtime.dart';
import '../../../shared/data/sync_service.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/state/in_app_alerts.dart';
import '../../../shared/widgets/not_found.dart';
import '../../../shared/widgets/online_badge.dart';
import '../../../shared/widgets/profile_avatar.dart';
import '../../../shared/widgets/status.dart';
import '../../auth/state/auth_controller.dart';

/// Balasan otomatis UMKM — hanya untuk sesi demo (`getAutoReply` prototipe).
String demoAutoReply(String text, Donation? tx) {
  final lower = text.toLowerCase();
  if (lower.contains('bukti') || lower.contains('foto')) {
    return tx?.proof != null
        ? 'Foto bukti penyerahan sudah kami unggah ya Kak. Silakan ketuk tombol "Lihat Bukti" di kartu transaksi atas.'
        : 'Siap Kak, segera setelah paket diterima penerima manfaat akan langsung kami unggah foto bukti penyerahannya ya!';
  }
  if (lower.contains('lokasi') || lower.contains('sampai') || lower.contains('mana')) {
    final live = tx?.liveTracking;
    return live != null
        ? 'Saat ini posisi terkini di: ${live.currentLocation} (${live.eta}). Kakak bisa pantau langsung di peta Live Location.'
        : 'Paket sedang dalam proses penyiapan dan akan segera berangkat ke titik penyaluran.';
  }
  if (lower.contains('terima kasih') || lower.contains('makasih')) {
    return 'Sama-sama Kak, terima kasih banyak sudah berbagi kebaikan melalui Shareasa! Semoga menjadi amal jariyah.';
  }
  return 'Baik Kak, pesan sudah kami terima dengan baik. Kami akan terus mengabari perkembangan penyalurannya ya!';
}

(Color bg, Color fg) _roleAvatarColors(AppRole role, bool isFidyah) => switch (role) {
      AppRole.umkm => isFidyah ? (AppColors.orange100, AppColors.orange600) : (AppColors.forest700, AppColors.white),
      AppRole.donor => (AppColors.orange100, AppColors.orange600),
      AppRole.beneficiary => (AppColors.sage100, AppColors.forest700),
      AppRole.admin => (AppColors.forest900, AppColors.orange500),
    };

String _roleLabel(AppRole role) => switch (role) {
      AppRole.umkm => 'Mitra UMKM',
      AppRole.donor => 'Donatur',
      AppRole.beneficiary => 'Penerima',
      AppRole.admin => 'Admin',
    };

BadgeTone _roleTone(AppRole role) => switch (role) {
      AppRole.umkm => BadgeTone.forest,
      AppRole.donor => BadgeTone.orange,
      AppRole.beneficiary => BadgeTone.info,
      AppRole.admin => BadgeTone.forest,
    };

/// CHAT-01 — Kotak Chat Transaksi 3 Pihak (Donatur, UMKM, Penerima).
class ChatInboxPage extends ConsumerStatefulWidget {
  const ChatInboxPage({super.key});

  @override
  ConsumerState<ChatInboxPage> createState() => _ChatInboxPageState();
}

class _ChatInboxPageState extends ConsumerState<ChatInboxPage> {
  int _tab = 0;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(_refreshChats);
  }

  Future<void> _refreshChats() async {
    if (!ref.read(syncEnabledProvider)) return;
    setState(() => _loading = true);
    try {
      await ref.read(syncServiceProvider).refreshChatsOnly();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openNewChatPicker(BuildContext context, AppData data, AppRole role) {
    final isRemote = ref.read(syncEnabledProvider);
    final options = <({String txId, ChatChannelType channel, String title, String subtitle, String? avatar, AppRole cpRole})>[];

    if (role == AppRole.donor) {
      for (final d in data.donations) {
        options.add((
          txId: d.id,
          channel: ChatChannelType.donorUmkm,
          title: d.umkmName,
          subtitle: '${d.id} · ${d.foodName}',
          avatar: d.umkmAvatarUrl.isEmpty ? null : d.umkmAvatarUrl,
          cpRole: AppRole.umkm,
        ));
        if (d.hasBeneficiary) {
          options.add((
            txId: d.id,
            channel: ChatChannelType.donorBeneficiary,
            title: d.beneficiaryName,
            subtitle: '${d.id} · Penerima (${d.foodName})',
            avatar: d.beneficiaryAvatarUrl.isEmpty ? null : d.beneficiaryAvatarUrl,
            cpRole: AppRole.beneficiary,
          ));
        }
      }
    } else if (role == AppRole.umkm) {
      for (final d in data.donations.where((d) => d.umkmId == data.myUmkmId)) {
        options.add((
          txId: d.id,
          channel: ChatChannelType.donorUmkm,
          title: d.donorName,
          subtitle: '${d.id} · Donatur (${d.foodName})',
          avatar: d.donorAvatarUrl.isEmpty ? null : d.donorAvatarUrl,
          cpRole: AppRole.donor,
        ));
        if (d.hasBeneficiary) {
          options.add((
            txId: d.id,
            channel: ChatChannelType.umkmBeneficiary,
            title: d.beneficiaryName,
            subtitle: '${d.id} · Penerima (${d.foodName})',
            avatar: d.beneficiaryAvatarUrl.isEmpty ? null : d.beneficiaryAvatarUrl,
            cpRole: AppRole.beneficiary,
          ));
        }
      }
      for (final r in data.requests.where((r) => r.umkmId == data.myUmkmId)) {
        options.add((
          txId: r.id,
          channel: ChatChannelType.umkmBeneficiary,
          title: r.beneficiaryName,
          subtitle: '${r.id} · Permintaan (${r.foodName})',
          avatar: r.beneficiaryAvatarUrl.isEmpty ? null : r.beneficiaryAvatarUrl,
          cpRole: AppRole.beneficiary,
        ));
      }
    } else {
      final benName = data.profileOf(AppRole.beneficiary).name;
      final reqs = isRemote
          ? data.requests
          : data.requests.where((r) => r.beneficiaryName == benName).toList();
      for (final r in reqs) {
        options.add((
          txId: r.id,
          channel: ChatChannelType.umkmBeneficiary,
          title: r.umkmName,
          subtitle: '${r.id} · ${r.foodName}',
          avatar: r.umkmAvatarUrl.isEmpty ? null : r.umkmAvatarUrl,
          cpRole: AppRole.umkm,
        ));
        if (r.hasLinkedDonor) {
          options.add((
            txId: r.id,
            channel: ChatChannelType.donorBeneficiary,
            title: r.donorName,
            subtitle: '${r.orderCode ?? r.id} · Donatur (${r.foodName})',
            avatar: r.donorAvatarUrl.isEmpty ? null : r.donorAvatarUrl,
            cpRole: AppRole.donor,
          ));
        }
      }
    }

    showShSheet<void>(
      context,
      title: 'Mulai Percakapan',
      builder: (ctx) => _NewChatPickerSheet(
        isRemote: isRemote,
        viewerRole: role,
        txOptions: options,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appStoreProvider);
    final auth = ref.watch(authControllerProvider);
    final role = auth.role;
    final isUmkm = role == AppRole.umkm;
    final isBen = role == AppRole.beneficiary;

    var chats = data.chats.where((c) {
      if (!c.involves(role)) return false;
      if (isUmkm && !ref.read(syncEnabledProvider)) return c.umkmId == data.myUmkmId;
      return true;
    }).toList();

    chats.sort((a, b) {
      final ta = a.lastMessageAt ?? a.messages.lastOrNull?.createdAt;
      final tb = b.lastMessageAt ?? b.messages.lastOrNull?.createdAt;
      if (ta == null && tb == null) return 0;
      if (ta == null) return 1;
      if (tb == null) return -1;
      return tb.compareTo(ta);
    });

    final total = chats.length;
    final labels = switch (role) {
      AppRole.donor || AppRole.admin => ['Semua ($total)', 'Donasi', 'Fidyah', 'Penerima'],
      AppRole.umkm => ['Semua ($total)', 'Donatur', 'Penerima'],
      AppRole.beneficiary => ['Semua ($total)', 'UMKM', 'Donatur'],
    };
    final safeTab = _tab.clamp(0, labels.length - 1);

    if (role == AppRole.donor) {
      if (safeTab == 1) chats = chats.where((c) => c.txType == 'food').toList();
      if (safeTab == 2) chats = chats.where((c) => c.txType == 'fidyah').toList();
      if (safeTab == 3) chats = chats.where((c) => c.channelType == ChatChannelType.donorBeneficiary).toList();
    } else if (role == AppRole.umkm) {
      if (safeTab == 1) chats = chats.where((c) => c.channelType == ChatChannelType.donorUmkm).toList();
      if (safeTab == 2) chats = chats.where((c) => c.channelType == ChatChannelType.umkmBeneficiary).toList();
    } else {
      if (safeTab == 1) chats = chats.where((c) => c.channelType == ChatChannelType.umkmBeneficiary).toList();
      if (safeTab == 2) chats = chats.where((c) => c.channelType == ChatChannelType.donorBeneficiary).toList();
    }

    final title = switch (role) {
      AppRole.donor || AppRole.admin => 'Chat Mitra UMKM',
      AppRole.umkm => 'Chat Donatur & Penerima',
      AppRole.beneficiary => 'Chat Transaksi',
    };

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: ShTopBar(
        title: title,
        actions: [
          ShIconButton(
            icon: Icons.add_comment_outlined,
            style: ShIconButtonStyle.soft,
            iconSize: 19,
            tooltip: 'Mulai Chat Baru',
            onTap: () => _openNewChatPicker(context, data, role),
          ),
        ],
      ),
      body: Column(
        children: [
          ShUnderlineTabs(
            labels: labels,
            index: safeTab,
            onChanged: (i) => setState(() => _tab = i),
          ),
          if (_loading) const LinearProgressIndicator(minHeight: 2, color: AppColors.forest700),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _refreshChats,
              color: AppColors.forest700,
              child: chats.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        StateBox(
                          icon: Icons.chat_bubble_outline_rounded,
                          title: 'Belum Ada Percakapan',
                          message: isBen
                              ? 'Chat dengan mitra UMKM atau Donatur akan muncul dari permintaan makanan Anda.'
                              : 'Chat dengan mitra UMKM, Donatur, atau Penerima akan muncul otomatis dari transaksi Anda.',
                          actionLabel: 'Mulai Percakapan',
                          onAction: () => _openNewChatPicker(context, data, role),
                        ),
                      ],
                    )
                  : ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                      itemCount: chats.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (_, i) {
                        final chat = chats[i];
                        final last = chat.messages.isEmpty ? null : chat.messages.last;
                        final unread = chat.unreadFor(role);
                        final cp = chat.counterpartFor(role, currentUid: auth.userId);
                        final tx = data.donationById(chat.txId);
                        final req = data.requestById(chat.requestId ?? chat.txId);
                        final fidyah = chat.txType == 'fidyah';
                        final (avatarBg, avatarFg) = _roleAvatarColors(cp.role, fidyah);

                        return ShCard(
                          padding: const EdgeInsets.all(12),
                          color: unread > 0 ? AppColors.sage50 : null,
                          borderColor: unread > 0 ? AppColors.sage400 : null,
                          onTap: () => context.push('/chat/${chat.txId}?channel=${chat.channelType.dbValue}'),
                          child: Row(
                            children: [
                              ProfileAvatar(
                                initials: initialsOf(cp.name),
                                imageUrl: cp.avatarUrl,
                                size: 48,
                                backgroundColor: avatarBg,
                                foregroundColor: avatarFg,
                                radius: 16,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(cp.name, style: AppText.cardTitle, overflow: TextOverflow.ellipsis),
                                        ),
                                        Text(last?.time ?? '', style: AppText.micro.muted),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 4,
                                      runSpacing: 4,
                                      children: [
                                        StatusBadge(_roleLabel(cp.role), tone: _roleTone(cp.role)),
                                        StatusBadge(
                                          chat.isDirect ? 'Chat Langsung' : chat.txId,
                                          tone: chat.isDirect
                                              ? BadgeTone.info
                                              : (fidyah ? BadgeTone.warning : BadgeTone.forest),
                                        ),
                                        if (tx != null) donationBadge(tx.status) else if (req != null) requestBadge(req.status),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            last?.text ?? 'Mulai percakapan...',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: unread > 0
                                                ? AppText.caption.w700.withColor(AppColors.textPrimary)
                                                : AppText.caption,
                                          ),
                                        ),
                                        if (unread > 0)
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: AppColors.orange500,
                                              borderRadius: BorderRadius.circular(AppRadius.pill),
                                            ),
                                            child: Text('$unread', style: AppText.micro.w700),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// CHAT-02 — Ruang Chat per transaksi 3 pihak (kartu konteks tersemat + balasan cepat + Realtime).
class ChatRoomPage extends ConsumerStatefulWidget {
  const ChatRoomPage({super.key, required this.txId, this.channelParam});
  final String txId;
  final String? channelParam;

  @override
  ConsumerState<ChatRoomPage> createState() => _ChatRoomPageState();
}

class _ChatRoomPageState extends ConsumerState<ChatRoomPage> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  Timer? _replyTimer;

  /// Balasan otomatis "vendor offline" sudah ditampilkan di sesi ini.
  bool _offlineNoticeShown = false;
  bool _loading = false;
  String? _loadError;
  ActiveRemoteChatIdNotifier? _activeChatNotifier;
  ActiveChatThreadIdNotifier? _activeThreadNotifier;

  ChatChannelType _resolvedChannel(AppRole role, [List<ChatThread>? chats]) {
    if (widget.channelParam != null && widget.channelParam!.isNotEmpty) {
      return ChatChannelType.fromDb(widget.channelParam);
    }
    if (widget.txId.startsWith('DM-') && chats != null) {
      final match = chats.where((c) => c.txId == widget.txId).firstOrNull;
      if (match != null) return match.channelType;
    }
    return AppStore.defaultChannelFor(widget.txId, role);
  }

  @override
  void initState() {
    super.initState();
    _activeChatNotifier = ref.read(activeRemoteChatIdProvider.notifier);
    _activeThreadNotifier = ref.read(activeChatThreadIdProvider.notifier);
    Future.microtask(_initRoom);
  }

  Future<void> _initRoom() async {
    if (!mounted) return;
    final auth = ref.read(authControllerProvider);
    final channel = _resolvedChannel(auth.role, ref.read(appStoreProvider).chats);
    final store = ref.read(appStoreProvider.notifier);
    final local = store.getOrCreateChat(widget.txId, channel: channel, viewer: auth.role);
    if (local != null) {
      store.markChatRead(widget.txId, auth.role, channel: channel);
      _activeChatNotifier?.setActive(local.remoteChatId);
      _activeThreadNotifier?.setActive(local.id);
      // Tutup pop-up pesan baru bila pengguna sudah membuka ruang chat-nya.
      ref.read(inAppAlertProvider.notifier).dismiss();
    }
    _scrollToEnd();

    if (ref.read(syncEnabledProvider)) {
      setState(() {
        _loading = true;
        _loadError = null;
      });
      try {
        if (widget.txId.startsWith('DM-')) {
          await ref.read(syncServiceProvider).refreshChatsOnly();
          if (!mounted) return;
          final updated = ref.read(appStoreProvider).chatByTx(widget.txId, channel) ??
              ref.read(appStoreProvider).chatByTx(widget.txId);
          _activeChatNotifier?.setActive(updated?.remoteChatId);
          if (updated != null) {
            store.markChatRead(widget.txId, auth.role, channel: updated.channelType);
          }
        } else {
          final remote = await store.ensureRemoteChat(widget.txId, channel, auth.role);
          if (!mounted) return;
          _activeChatNotifier?.setActive(remote.remoteChatId);
          store.markChatRead(widget.txId, auth.role, channel: channel);
        }
        setState(() => _loading = false);
        _scrollToEnd();
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _loading = false;
          _loadError = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  @override
  void dispose() {
    _replyTimer?.cancel();
    final notifier = _activeChatNotifier;
    if (notifier != null) {
      Future.microtask(() => notifier.setActive(null));
    }
    final threadNotifier = _activeThreadNotifier;
    if (threadNotifier != null) {
      Future.microtask(() => threadNotifier.setActive(null));
    }
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send(String raw, {String? retryId}) async {
    final text = raw.trim();
    if (text.isEmpty) return;
    final auth = ref.read(authControllerProvider);
    final channel = _resolvedChannel(auth.role, ref.read(appStoreProvider).chats);
    final store = ref.read(appStoreProvider.notifier);
    if (retryId == null) _input.clear();
    _scrollToEnd();

    if (auth.isDemo && auth.role == AppRole.donor && channel == ChatChannelType.donorUmkm) {
      store.sendChatMessage(widget.txId, auth.role, text, channel: channel);
      _scrollToEnd();
      _replyTimer?.cancel();
      _replyTimer = Timer(const Duration(milliseconds: 1200), () {
        if (!mounted) return;
        final tx = ref.read(appStoreProvider).donationById(widget.txId);
        store.sendChatMessage(widget.txId, AppRole.umkm, demoAutoReply(text, tx), autoReply: true, channel: channel);
        _scrollToEnd();
      });
      return;
    }

    final error = await store.sendChatMessageAsync(
      txId: widget.txId,
      channel: channel,
      sender: auth.role,
      text: text,
      retryMessageId: retryId,
    );
    if (mounted) {
      _scrollToEnd();
      if (error != null) showShToast(context, error, ToastType.error);
      if (error == null) _maybeOfflineAutoReply(channel);
    }
  }

  /// Toko UMKM lawan bicara (bila percakapan ini dengan UMKM).
  Umkm? _counterpartStore(AppData data, AppRole me) {
    if (me == AppRole.umkm) return null;
    final chat = data.chatByTx(widget.txId, _resolvedChannel(me, data.chats));
    if (chat != null && !chat.involves(AppRole.umkm)) return null;
    final req = data.requestById(widget.txId) ?? data.requestById(chat?.requestId);
    final tx = data.donationById(widget.txId);
    return data.umkmById(tx?.umkmId ?? req?.umkmId ?? chat?.umkmId);
  }

  /// Vendor sedang offline → balasan otomatis sekali per sesi chat (hanya tampil di
  /// perangkat ini, tidak tersimpan sebagai pesan vendor).
  void _maybeOfflineAutoReply(ChatChannelType channel) {
    if (_offlineNoticeShown) return;
    final me = ref.read(authControllerProvider).role;
    final umkm = _counterpartStore(ref.read(appStoreProvider), me);
    if (umkm == null || umkm.isActiveNow) return;
    _offlineNoticeShown = true;
    ref.read(appStoreProvider.notifier).sendChatMessage(
          widget.txId,
          AppRole.umkm,
          'Pesan otomatis: ${umkm.name} sedang offline. Pesanmu sudah terkirim dan akan '
          'dibalas saat vendor aktif kembali.',
          autoReply: true,
          channel: channel,
        );
    _scrollToEnd();
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appStoreProvider);
    final auth = ref.watch(authControllerProvider);
    final channel = _resolvedChannel(auth.role, data.chats);
    final chat = data.chatByTx(widget.txId, channel) ??
        (widget.txId.startsWith('DM-') ? data.chatByTx(widget.txId) : null);
    final req = data.requestById(widget.txId) ?? data.requestById(chat?.requestId);
    final tx = data.donationById(widget.txId) ?? (req?.orderCode != null ? data.donationById(req!.orderCode!) : null);
    final isDirectChat = (chat?.isDirect ?? false) || widget.txId.startsWith('DM-');

    if (tx == null && req == null && chat == null) {
      if (_loading) {
        return const Scaffold(
          backgroundColor: AppColors.chatStream,
          appBar: ShTopBar(title: 'Chat'),
          body: Center(child: CircularProgressIndicator()),
        );
      }
      return const NotFoundScaffold(
        title: 'Chat Transaksi',
        heading: 'Percakapan Tidak Ditemukan',
        message: 'Transaksi atau percakapan tidak ditemukan.',
        actionLabel: 'Kembali ke Chat',
        actionRoute: '/chat',
        icon: Icons.chat_bubble_outline_rounded,
      );
    }

    final me = auth.role;
    final cp = chat?.counterpartFor(me, currentUid: auth.userId) ??
        (
          name: req != null
              ? (me == AppRole.umkm ? req.beneficiaryName : req.umkmName)
              : (me == AppRole.umkm ? tx!.donorName : tx!.umkmName),
          role: me == AppRole.umkm ? (req != null ? AppRole.beneficiary : AppRole.donor) : AppRole.umkm,
          avatarUrl: null,
        );
    final isFidyah = tx?.isFidyah ?? (chat?.txType == 'fidyah');
    final (avatarBg, avatarFg) = _roleAvatarColors(cp.role, isFidyah);

    final (String actionLabel, String actionRoute) = switch (me) {
      AppRole.umkm => req != null
          ? ('Kelola', '/umkm/requests/${req.id}')
          : ('Kelola', '/umkm/distributions/${tx?.id ?? widget.txId}/status'),
      AppRole.beneficiary => ('Detail', '/beneficiary/request/${req?.id ?? widget.txId}/status'),
      AppRole.donor || AppRole.admin => tx?.status == DonationStatus.completed
          ? ('Lihat Bukti', '/donor/donation/${tx!.id}/proof')
          : ('Lacak Live', '/donor/donation/${tx?.id ?? widget.txId}/track'),
    };

    final quick = switch (me) {
      AppRole.umkm => channel == ChatChannelType.umkmBeneficiary
          ? const [
              'Permintaan sudah kami setujui, silakan datang sesuai slot',
              'Paket makanan sudah siap diambil di kasir',
              'Jangan lupa bawa kode pengambilan SHR ya',
            ]
          : const [
              'Pesanan sedang kami siapkan hangat',
              'Relawan sedang menuju lokasi penyaluran',
              'Sudah selesai disalurkan, bukti telah diunggah',
            ],
      AppRole.beneficiary => channel == ChatChannelType.donorBeneficiary
          ? const [
              'Terima kasih banyak atas donasi makanannya!',
              'Paket sudah kami terima dengan baik dan layak konsumsi',
            ]
          : const [
              'Apakah makanan sudah siap diambil?',
              'Saya sedang dalam perjalanan menuju lokasi UMKM',
              'Terima kasih banyak atas bantuannya!',
            ],
      AppRole.donor || AppRole.admin => channel == ChatChannelType.donorBeneficiary
          ? const [
              'Semoga paket makanannya bermanfaat ya!',
              'Apakah paket makanannya sudah diterima dengan baik?',
            ]
          : const [
              'Sudah sampai tahap mana ya?',
              'Lokasi penyalurannya di mana saat ini?',
              'Bisa kirim foto bukti penyaluran?',
              'Terima kasih banyak!',
            ],
    };

    final messages = chat?.messages ?? const <ChatMessage>[];

    return Scaffold(
      backgroundColor: AppColors.chatStream,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: AppColors.textPrimary),
          onPressed: () => context.pop(),
        ),
        titleSpacing: 0,
        title: Row(
          children: [
            ProfileAvatar(
              initials: initialsOf(cp.name),
              imageUrl: cp.avatarUrl,
              size: 36,
              backgroundColor: avatarBg,
              foregroundColor: avatarFg,
              radius: 12,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(cp.name, style: AppText.bodySm.w800, maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (_counterpartStore(data, me) case final store?)
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            _roleLabel(cp.role),
                            style: AppText.micro.muted,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        UmkmOnlineBadge(umkm: store, small: true),
                      ],
                    )
                  else
                    Text(_roleLabel(cp.role), style: AppText.micro.muted),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (!isDirectChat)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: ShButton(
                label: actionLabel,
                variant: ShButtonVariant.secondary,
                small: true,
                onPressed: () => context.push(actionRoute),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: const BoxDecoration(
              color: AppColors.cream50,
              border: Border(
                top: BorderSide(color: AppColors.border),
                bottom: BorderSide(color: AppColors.border),
              ),
            ),
            child: isDirectChat
                ? Row(
                    children: [
                      const IconBox(
                        icon: Icons.forum_outlined,
                        bg: AppColors.sage100,
                        fg: AppColors.forest700,
                        size: 38,
                        iconSize: 18,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Chat Langsung · ${widget.txId}', style: AppText.micro.forest.num),
                            const SizedBox(height: 2),
                            Text(
                              'Terhubung langsung antar akun terdaftar Shareasa (${channel.label})',
                              style: AppText.caption.w700.withColor(AppColors.textPrimary),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                : Row(
              children: [
                IconBox(
                  icon: isFidyah
                      ? Icons.calculate_outlined
                      : (req != null && tx == null ? Icons.restaurant_rounded : Icons.card_giftcard_rounded),
                  bg: isFidyah ? AppColors.orange100 : AppColors.sage100,
                  fg: isFidyah ? AppColors.orange600 : AppColors.forest700,
                  size: 38,
                  iconSize: 18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(widget.txId, style: AppText.micro.forest.num),
                          const SizedBox(width: 8),
                          if (tx != null)
                            Flexible(child: donationBadge(tx.status))
                          else if (req != null)
                            Flexible(child: requestBadge(req.status)),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        req != null && tx == null
                            ? '${req.foodName} · ${req.portions} porsi'
                            : '${tx?.foodName ?? chat?.foodName ?? '-'} · ${tx?.portions ?? req?.portions ?? 0} porsi',
                        style: AppText.caption.w700.withColor(AppColors.textPrimary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  tx != null ? formatRupiah(tx.totalAmount) : (req?.pickupCode ?? ''),
                  style: AppText.caption.w800.forest.num,
                ),
              ],
            ),
          ),
          if (_loading) const LinearProgressIndicator(minHeight: 2, color: AppColors.forest700),
          Expanded(
            child: _loadError != null && messages.isEmpty
                ? Center(
                    child: StateBox(
                      icon: Icons.wifi_off_rounded,
                      variant: StateVariant.error,
                      title: 'Gagal Memuat Percakapan',
                      message: _loadError!,
                      actionLabel: 'Coba Lagi',
                      onAction: _initRoom,
                    ),
                  )
                : messages.isEmpty && !_loading
                    ? ListView(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                        children: [
                          _ChannelPill(channel: channel, txId: widget.txId, isFidyah: isFidyah),
                          const SizedBox(height: 32),
                          StateBox(
                            icon: Icons.forum_outlined,
                            title: 'Belum Ada Pesan',
                            message: 'Mulai percakapan dengan ${cp.name} mengenai transaksi ${widget.txId}.',
                          ),
                        ],
                      )
                    : ListView(
                        controller: _scroll,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        children: [
                          _ChannelPill(channel: channel, txId: widget.txId, isFidyah: isFidyah),
                          if (auth.isDemo && me == AppRole.donor && channel == ChatChannelType.donorUmkm)
                            Center(
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Text('Mode demo: balasan UMKM dibuat otomatis (simulasi).', style: AppText.micro.muted),
                              ),
                            ),
                          for (final m in messages)
                            _Bubble(
                              message: m,
                              isMe: (auth.userId != null && m.senderId != null)
                                  ? m.senderId == auth.userId
                                  : m.senderRole == me,
                              onRetry: m.status == MessageDeliveryStatus.failed
                                  ? () => _send(m.text, retryId: m.id)
                                  : null,
                            ),
                        ],
                      ),
          ),
          if (_counterpartStore(data, me) case final store? when !store.isActiveNow)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              color: AppColors.warningBg,
              child: Row(
                children: [
                  const Icon(Icons.schedule_rounded, size: 16, color: AppColors.warning),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${store.name} sedang offline. Pesan tetap terkirim & dibalas saat vendor aktif kembali.',
                      style: AppText.micro.copyWith(color: AppColors.warning, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          Container(
            color: AppColors.white,
            child: SafeArea(
              top: false,
              child: Column(
                children: [
                  Container(
                    decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.border))),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                      child: Row(
                        children: [
                          for (final q in quick) ...[
                            ShChip(label: q, active: false, onTap: () => _send(q)),
                            const SizedBox(width: 6),
                          ],
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _input,
                            onSubmitted: _send,
                            textInputAction: TextInputAction.send,
                            style: AppText.bodySm,
                            decoration: InputDecoration(
                              hintText: 'Tulis pesan untuk ${cp.name}...',
                              hintStyle: AppText.bodySm.muted,
                              isDense: true,
                              filled: true,
                              fillColor: AppColors.cream50,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(AppRadius.pill),
                                borderSide: const BorderSide(color: AppColors.border, width: 1.5),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(AppRadius.pill),
                                borderSide: const BorderSide(color: AppColors.border, width: 1.5),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(AppRadius.pill),
                                borderSide: const BorderSide(color: AppColors.forest700, width: 1.5),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Material(
                          color: AppColors.forest700,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => _send(_input.text),
                            child: const SizedBox(
                              width: 40,
                              height: 40,
                              child: Icon(Icons.send_rounded, size: 17, color: AppColors.white, semanticLabel: 'Kirim pesan'),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChannelPill extends StatelessWidget {
  const _ChannelPill({required this.channel, required this.txId, required this.isFidyah});
  final ChatChannelType channel;
  final String txId;
  final bool isFidyah;

  @override
  Widget build(BuildContext context) {
    final prefix = txId.startsWith('DM-')
        ? 'Chat Langsung'
        : txId.startsWith('REQ-')
            ? 'Permintaan Makanan'
            : (isFidyah ? 'Transaksi Fidyah' : 'Transaksi Donasi');
    return Center(
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0x14493A30),
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Text(
          '$prefix · $txId · ${channel.label}',
          style: AppText.micro.w700.secondary,
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.isMe, this.onRetry});
  final ChatMessage message;
  final bool isMe;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final isFailed = message.status == MessageDeliveryStatus.failed;
    final isSending = message.status == MessageDeliveryStatus.sending;

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onTap: isFailed ? onRetry : null,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                  decoration: BoxDecoration(
                    color: isFailed
                        ? AppColors.errorBg
                        : (isMe ? AppColors.forest700 : AppColors.white),
                    border: isFailed
                        ? Border.all(color: AppColors.error)
                        : (isMe ? null : Border.all(color: AppColors.border)),
                    boxShadow: AppShadows.xs,
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(16),
                      topRight: const Radius.circular(16),
                      bottomLeft: Radius.circular(isMe ? 16 : 4),
                      bottomRight: Radius.circular(isMe ? 4 : 16),
                    ),
                  ),
                  child: Text(
                    message.text,
                    style: AppText.bodySm.copyWith(
                      height: 1.45,
                      color: isFailed
                          ? AppColors.error
                          : (isMe ? AppColors.white : AppColors.textPrimary),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(message.time, style: AppText.micro.muted.copyWith(fontSize: 10.5, fontWeight: FontWeight.w400)),
                  if (isMe) ...[
                    const SizedBox(width: 4),
                    if (isSending)
                      const SizedBox(
                        width: 11,
                        height: 11,
                        child: CircularProgressIndicator(strokeWidth: 1.5, color: AppColors.textMuted),
                      )
                    else if (isFailed)
                      GestureDetector(
                        onTap: onRetry,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.error_outline_rounded, size: 13, color: AppColors.error),
                            const SizedBox(width: 2),
                            Text('Gagal · Ketuk ulangi', style: AppText.micro.error),
                          ],
                        ),
                      )
                    else
                      Icon(
                        Icons.done_all_rounded,
                        size: 13,
                        color: message.read ? AppColors.forest700 : AppColors.textMuted,
                      ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NewChatPickerSheet extends ConsumerStatefulWidget {
  const _NewChatPickerSheet({
    required this.isRemote,
    required this.viewerRole,
    required this.txOptions,
  });

  final bool isRemote;
  final AppRole viewerRole;
  final List<({String txId, ChatChannelType channel, String title, String subtitle, String? avatar, AppRole cpRole})> txOptions;

  @override
  ConsumerState<_NewChatPickerSheet> createState() => _NewChatPickerSheetState();
}

class _NewChatPickerSheetState extends ConsumerState<_NewChatPickerSheet> {
  final _searchCtrl = TextEditingController();
  List<ChatContact> _contacts = const [];
  bool _loading = false;
  bool _opening = false;
  String? _error;
  AppRole? _filterRole;

  @override
  void initState() {
    super.initState();
    if (widget.isRemote) {
      Future.microtask(_loadContacts);
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadContacts() async {
    final repo = ref.read(supabaseRepositoryProvider);
    if (repo == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await repo.loadChatContacts();
      if (!mounted) return;
      setState(() {
        _contacts = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Gagal memuat daftar pengguna: ${e.toString().replaceFirst('Exception: ', '')}';
      });
    }
  }

  Future<void> _openDirect(ChatContact c) async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      final thread = await ref.read(appStoreProvider.notifier).ensureDirectChat(
            targetUserId: c.id,
            umkmId: c.umkmId,
            viewer: widget.viewerRole,
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      context.push('/chat/${thread.txId}?channel=${thread.channelType.dbValue}');
    } catch (e) {
      if (!mounted) return;
      setState(() => _opening = false);
      showShToast(context, e.toString().replaceFirst('Exception: ', ''), ToastType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _searchCtrl.text.trim().toLowerCase();
    final filteredContacts = [
      for (final c in _contacts)
        if ((_filterRole == null || c.role == _filterRole) &&
            (q.isEmpty ||
                c.displayName.toLowerCase().contains(q) ||
                c.name.toLowerCase().contains(q) ||
                c.city.toLowerCase().contains(q)))
          c,
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.txOptions.isNotEmpty) ...[
          Text('Berdasarkan Transaksi / Permintaan', style: AppText.caption.w700),
          const SizedBox(height: 8),
          for (final o in widget.txOptions) ...[
            ShCard(
              padding: const EdgeInsets.all(12),
              onTap: () {
                Navigator.of(context).pop();
                context.push('/chat/${o.txId}?channel=${o.channel.dbValue}');
              },
              child: Row(
                children: [
                  ProfileAvatar(
                    initials: initialsOf(o.title),
                    imageUrl: o.avatar,
                    size: 40,
                    backgroundColor: _roleAvatarColors(o.cpRole, false).$1,
                    foregroundColor: _roleAvatarColors(o.cpRole, false).$2,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text(o.title, style: AppText.bodySm.w700, overflow: TextOverflow.ellipsis)),
                            const SizedBox(width: 6),
                            StatusBadge(_roleLabel(o.cpRole), tone: _roleTone(o.cpRole)),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(o.subtitle, style: AppText.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 8),
        ],
        if (widget.isRemote) ...[
          Row(
            children: [
              Expanded(child: Text('Pengguna & Mitra Terdaftar', style: AppText.caption.w700)),
              if (_loading || _opening)
                const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
            ],
          ),
          const SizedBox(height: 8),
          ShSearchBar(
            controller: _searchCtrl,
            hint: 'Cari nama Donatur, UMKM, atau Penerima...',
            onChanged: (_) => setState(() {}),
            onClear: () => setState(_searchCtrl.clear),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ShChip(
                  label: 'Semua',
                  active: _filterRole == null,
                  onTap: () => setState(() => _filterRole = null),
                ),
                const SizedBox(width: 6),
                for (final r in const [AppRole.umkm, AppRole.donor, AppRole.beneficiary]) ...[
                  ShChip(
                    label: _roleLabel(r),
                    active: _filterRole == r,
                    onTap: () => setState(() => _filterRole = r),
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (_error != null)
            StateBox(
              icon: Icons.wifi_off_rounded,
              variant: StateVariant.error,
              title: 'Gagal Memuat Kontak',
              message: _error!,
              actionLabel: 'Coba Lagi',
              onAction: _loadContacts,
            )
          else if (!_loading && filteredContacts.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(
                'Belum ada akun lain yang cocok dengan pencarian Anda.',
                style: AppText.bodySm.secondary,
                textAlign: TextAlign.center,
              ),
            )
          else
            for (final c in filteredContacts) ...[
              ShCard(
                padding: const EdgeInsets.all(12),
                onTap: () => _openDirect(c),
                child: Row(
                  children: [
                    ProfileAvatar(
                      initials: initialsOf(c.displayName),
                      imageUrl: c.avatarUrl,
                      size: 40,
                      backgroundColor: _roleAvatarColors(c.role, false).$1,
                      foregroundColor: _roleAvatarColors(c.role, false).$2,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(c.displayName, style: AppText.bodySm.w700, overflow: TextOverflow.ellipsis),
                              ),
                              const SizedBox(width: 6),
                              StatusBadge(_roleLabel(c.role), tone: _roleTone(c.role)),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            [
                              if (c.role == AppRole.umkm && (c.umkmName?.isNotEmpty ?? false) && c.name != c.umkmName)
                                c.name,
                              if (c.city.isNotEmpty) c.city,
                              if (c.role == AppRole.umkm) (c.isOnline ? 'Online' : 'Offline'),
                            ].join(' · '),
                            style: AppText.caption,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
        ] else if (widget.txOptions.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'Belum ada transaksi atau permintaan aktif untuk memulai percakapan.',
              style: AppText.bodySm.secondary,
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }
}
