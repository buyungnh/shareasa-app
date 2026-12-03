import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/widgets/not_found.dart';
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

/// CHAT-01 — Kotak Chat Transaksi (Semua / Donasi / Fidyah).
class ChatInboxPage extends ConsumerStatefulWidget {
  const ChatInboxPage({super.key});

  @override
  ConsumerState<ChatInboxPage> createState() => _ChatInboxPageState();
}

class _ChatInboxPageState extends ConsumerState<ChatInboxPage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appStoreProvider);
    final role = ref.watch(authControllerProvider.select((a) => a.role));
    final isUmkm = role == AppRole.umkm;
    var chats = isUmkm ? data.chats.where((c) => c.umkmId == data.myUmkmId).toList() : data.chats;
    final total = chats.length;
    if (_tab == 1) chats = chats.where((c) => c.txType == 'food').toList();
    if (_tab == 2) chats = chats.where((c) => c.txType == 'fidyah').toList();

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: ShTopBar(title: isUmkm ? 'Chat Donatur' : 'Chat Mitra UMKM'),
      body: Column(
        children: [
          ShUnderlineTabs(
            labels: ['Semua ($total)', 'Donasi', 'Fidyah'],
            index: _tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
          Expanded(
            child: chats.isEmpty
                ? SingleChildScrollView(
                    child: StateBox(
                      icon: Icons.chat_bubble_outline_rounded,
                      title: 'Belum Ada Percakapan',
                      message:
                          'Chat dengan mitra UMKM atau Donatur akan muncul otomatis dari transaksi Donasi dan Fidyah Anda.',
                      actionLabel: isUmkm ? 'Lihat Distribusi' : 'Lihat Riwayat Donasi',
                      onAction: () => context.go(isUmkm ? '/umkm/distributions' : '/donor/history'),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                    itemCount: chats.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, i) {
                      final chat = chats[i];
                      final last = chat.messages.isEmpty ? null : chat.messages.last;
                      final unread = chat.unreadFor(role);
                      final title = isUmkm ? chat.donorName : chat.umkmName;
                      final tx = data.donationById(chat.txId);
                      final fidyah = chat.txType == 'fidyah';
                      return ShCard(
                        padding: const EdgeInsets.all(12),
                        color: unread > 0 ? AppColors.sage50 : null,
                        borderColor: unread > 0 ? AppColors.sage400 : null,
                        onTap: () => context.push('/chat/${chat.txId}'),
                        child: Row(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: fidyah ? AppColors.orange100 : AppColors.forest700,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Text(
                                initialsOf(title),
                                style: AppText.cardTitle.w800.copyWith(
                                  color: fidyah ? AppColors.orange600 : AppColors.white,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(title, style: AppText.cardTitle, overflow: TextOverflow.ellipsis),
                                      ),
                                      Text(last?.time ?? '', style: AppText.micro.muted),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Wrap(
                                    spacing: 4,
                                    runSpacing: 4,
                                    children: [
                                      StatusBadge(chat.txId, tone: fidyah ? BadgeTone.warning : BadgeTone.forest),
                                      if (tx != null) donationBadge(tx.status),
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
        ],
      ),
    );
  }
}

/// CHAT-02 — Ruang Chat per transaksi (kartu konteks tersemat + balasan cepat).
class ChatRoomPage extends ConsumerStatefulWidget {
  const ChatRoomPage({super.key, required this.txId});
  final String txId;

  @override
  ConsumerState<ChatRoomPage> createState() => _ChatRoomPageState();
}

class _ChatRoomPageState extends ConsumerState<ChatRoomPage> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  Timer? _replyTimer;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      final store = ref.read(appStoreProvider.notifier);
      if (store.getOrCreateChat(widget.txId) != null) {
        store.markChatRead(widget.txId, ref.read(authControllerProvider).role);
      }
      _scrollToEnd();
    });
  }

  @override
  void dispose() {
    _replyTimer?.cancel();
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

  void _send(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return;
    final auth = ref.read(authControllerProvider);
    final store = ref.read(appStoreProvider.notifier);
    store.sendChatMessage(widget.txId, auth.role, text);
    _input.clear();
    _scrollToEnd();
    if (auth.isDemo && auth.role == AppRole.donor) {
      _replyTimer?.cancel();
      _replyTimer = Timer(const Duration(milliseconds: 1200), () {
        if (!mounted) return;
        final tx = ref.read(appStoreProvider).donationById(widget.txId);
        store.sendChatMessage(widget.txId, AppRole.umkm, demoAutoReply(text, tx), autoReply: true);
        _scrollToEnd();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appStoreProvider);
    final auth = ref.watch(authControllerProvider);
    final chat = data.chatByTx(widget.txId);
    final tx = data.donationById(widget.txId);
    if (tx == null) {
      return const NotFoundScaffold(
        title: 'Chat Transaksi',
        heading: 'Percakapan Tidak Ditemukan',
        message: 'Transaksi tidak ditemukan untuk memulai chat.',
        actionLabel: 'Kembali ke Chat',
        actionRoute: '/chat',
        icon: Icons.chat_bubble_outline_rounded,
      );
    }
    final isUmkm = auth.role == AppRole.umkm;
    final me = isUmkm ? AppRole.umkm : AppRole.donor;
    final counterpart = isUmkm ? tx.donorName : tx.umkmName;
    final done = tx.status == DonationStatus.completed;
    final (actionLabel, actionRoute) = isUmkm
        ? ('Kelola', '/umkm/distributions/${tx.id}/status')
        : done
            ? ('Lihat Bukti', '/donor/donation/${tx.id}/proof')
            : ('Lacak Live', '/donor/donation/${tx.id}/track');
    final quick = isUmkm
        ? const [
            'Pesanan sedang kami siapkan hangat',
            'Relawan sedang menuju lokasi penyaluran',
            'Sudah selesai disalurkan, bukti telah diunggah',
          ]
        : const [
            'Sudah sampai tahap mana ya?',
            'Lokasi penyalurannya di mana saat ini?',
            'Bisa kirim foto bukti penyaluran?',
            'Terima kasih banyak!',
          ];

    return Scaffold(
      backgroundColor: AppColors.chatStream,
      appBar: ShTopBar(
        title: counterpart,
        actions: [
          ShButton(
            label: actionLabel,
            variant: ShButtonVariant.secondary,
            small: true,
            onPressed: () => context.push(actionRoute),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: const BoxDecoration(
              color: AppColors.cream50,
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                IconBox(
                  icon: tx.isFidyah ? Icons.calculate_outlined : Icons.card_giftcard_rounded,
                  bg: tx.isFidyah ? AppColors.orange100 : AppColors.sage100,
                  fg: tx.isFidyah ? AppColors.orange600 : AppColors.forest700,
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
                          Text(tx.id, style: AppText.micro.forest.num),
                          const SizedBox(width: 8),
                          Flexible(child: donationBadge(tx.status)),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${tx.foodName} · ${tx.portions} porsi',
                        style: AppText.caption.w700.withColor(AppColors.textPrimary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(formatRupiah(tx.totalAmount), style: AppText.caption.w800.forest.num),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              children: [
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0x14493A30),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      'Transaksi ${tx.isFidyah ? 'Fidyah' : 'Donasi'} · ${tx.id}',
                      style: AppText.micro.w700.secondary,
                    ),
                  ),
                ),
                if (auth.isDemo && !isUmkm)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text('Mode demo: balasan UMKM dibuat otomatis (simulasi).', style: AppText.micro.muted),
                    ),
                  ),
                for (final m in chat?.messages ?? const <ChatMessage>[])
                  _Bubble(message: m, isMe: m.senderRole == me),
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
                              hintText: 'Tulis pesan untuk $counterpart...',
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

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.isMe});
  final ChatMessage message;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                decoration: BoxDecoration(
                  color: isMe ? AppColors.forest700 : AppColors.white,
                  border: isMe ? null : Border.all(color: AppColors.border),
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
                    color: isMe ? AppColors.white : AppColors.textPrimary,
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
                    const Icon(Icons.done_all_rounded, size: 13, color: AppColors.forest700),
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
