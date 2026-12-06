import 'dart:math';

import 'package:image_picker/image_picker.dart' show XFile;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';
import 'supabase_mappers.dart';

/// Hasil pemuatan data dari Supabase untuk satu pengguna (sudah difilter RLS).
class RemoteSnapshot {
  const RemoteSnapshot({
    required this.umkms,
    required this.products,
    required this.donations,
    required this.requests,
    required this.chats,
    required this.notifications,
    required this.orderIdByCode,
    required this.requestIdByCode,
    this.myUmkmId,
  });

  final List<Umkm> umkms;
  final List<FoodProduct> products;
  final List<Donation> donations;
  final List<FoodRequest> requests;
  final List<ChatThread> chats;
  final List<AppNotification> notifications;

  /// Kode transaksi (`DON-…`) → UUID baris `orders`.
  final Map<String, String> orderIdByCode;

  /// Kode permintaan (`REQ-…`) → UUID baris `food_requests`.
  final Map<String, String> requestIdByCode;
  final String? myUmkmId;
}

/// Semua akses data Supabase (selain Auth). UI tidak memanggil kelas ini langsung —
/// lewat [SyncService] yang dipicu oleh `AppStore`.
class SupabaseRepository {
  SupabaseRepository(this._c);

  final SupabaseClient _c;
  final Map<String, String> _orderIds = {};
  final Map<String, String> _requestIds = {};

  String get _uid => _c.auth.currentUser!.id;

  /// UUID v4 untuk produk baru (id dibuat di aplikasi agar tampilan langsung konsisten).
  static String newUuid() {
    final r = Random.secure();
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  // ---------------------------------------------------------------- muat
  /// Muat katalog publik (`umkm` & `products`) dari Supabase — bisa dipanggil tanpa
  /// akun penuh (RLS mengizinkan SELECT publik) sehingga data UMKM nyata Surabaya
  /// dan menunya langsung tampil di beranda, katalog, dan peta.
  Future<({List<Umkm> umkms, List<FoodProduct> products})> loadPublicCatalog() async {
    final umkmRows = await _c.from('umkm').select().order('nama_umkm');
    final productRows = await _c.from('products').select().order('created_at', ascending: false);
    return (
      umkms: [for (final r in umkmRows) DbMap.umkm(r)],
      products: [for (final r in productRows) DbMap.product(r)],
    );
  }

  Future<RemoteSnapshot> loadAll(AppRole role) async {
    final umkmRows = await _c.from('umkm').select();
    final umkms = [for (final r in umkmRows) DbMap.umkm(r)];
    final umkmById = {for (final u in umkms) u.id: u};
    String? myUmkmId;
    if (role == AppRole.umkm) {
      final mine = umkmRows.where((r) => r['owner_id'] == _uid).firstOrNull;
      myUmkmId = mine?['id'] as String?;
    }

    final productRows = await _c.from('products').select().order('created_at', ascending: false);
    final orderRows = await _c.from('orders').select().order('created_at', ascending: false);
    final requestRows = await _c.from('food_requests').select().order('created_at', ascending: false);
    final notifRows = await _c.from('notifications').select().order('created_at', ascending: false).limit(100);

    _orderIds
      ..clear()
      ..addEntries(orderRows.where((r) => r['kode'] != null).map((r) => MapEntry('${r['kode']}', '${r['id']}')));
    _requestIds
      ..clear()
      ..addEntries(requestRows.map((r) => MapEntry('${r['kode']}', '${r['id']}')));

    Map<String, dynamic> orderCounterparts = const {};
    Map<String, dynamic> requestCounterparts = const {};
    try {
      final cp = await _c.rpc('get_transaction_counterparts');
      if (cp is Map) {
        orderCounterparts = (cp['orders'] as Map?)?.cast<String, dynamic>() ?? const {};
        requestCounterparts = (cp['requests'] as Map?)?.cast<String, dynamic>() ?? const {};
      }
    } catch (_) {}

    final donations = [
      for (final r in orderRows)
        DbMap.donation(
          r,
          umkms: umkmById,
          counterparts: orderCounterparts['${r['kode'] ?? r['id']}'] as Map<String, dynamic>?,
        ),
    ];
    final requests = [
      for (final r in requestRows)
        DbMap.request(
          r,
          umkms: umkmById,
          counterparts: requestCounterparts['${r['kode']}'] as Map<String, dynamic>?,
        ),
    ];
    final chats = await loadChats(role, donations: donations);

    return RemoteSnapshot(
      umkms: umkms,
      products: [for (final r in productRows) DbMap.product(r)],
      donations: donations,
      requests: requests,
      chats: chats,
      notifications: [for (final r in notifRows) DbMap.notification(r, role)],
      orderIdByCode: Map.of(_orderIds),
      requestIdByCode: Map.of(_requestIds),
      myUmkmId: myUmkmId,
    );
  }

  /// Muat seluruh percakapan 3 pihak yang melibatkan pengguna yang sedang login.
  Future<List<ChatThread>> loadChats(AppRole role, {List<Donation> donations = const []}) async {
    try {
      final rawThreads = await _c.rpc('get_my_chat_threads');
      final threadList = (rawThreads as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? [];
      if (threadList.isEmpty) return const [];

      final chatIds = [for (final t in threadList) '${t['id']}'];
      final msgRows = await _c
          .from('chat_messages')
          .select()
          .inFilter('chat_id', chatIds)
          .order('created_at');

      final byChat = <String, List<Map<String, dynamic>>>{};
      for (final m in msgRows) {
        final cid = '${m['chat_id'] ?? ''}';
        if (cid.isEmpty) continue;
        byChat.putIfAbsent(cid, () => []).add(m);
      }

      final chats = <ChatThread>[];
      for (final t in threadList) {
        final cid = '${t['id']}';
        final temp = DbMap.chatThread(t, messages: const [], viewerRole: role);
        final rows = byChat[cid] ?? const [];
        final messages = [
          for (final m in rows)
            DbMap.chatMessage(
              m,
              donorName: temp.donorName,
              umkmName: temp.umkmName,
              beneficiaryName: temp.beneficiaryName.isEmpty ? 'Penerima Manfaat' : temp.beneficiaryName,
            ),
        ];
        chats.add(DbMap.chatThread(t, messages: messages, viewerRole: role));
      }
      return chats;
    } catch (_) {
      // Fallback kompatibilitas jika RPC `get_my_chat_threads` belum tersedia.
      if (role == AppRole.beneficiary || donations.isEmpty) return const [];
      final orderIds = [
        for (final d in donations)
          if (_orderIds[d.id] != null) _orderIds[d.id]!,
      ];
      if (orderIds.isEmpty) return const [];
      final msgRows = await _c
          .from('chat_messages')
          .select()
          .inFilter('order_id', orderIds)
          .order('created_at');
      final chats = <ChatThread>[];
      for (final d in donations) {
        final orderId = _orderIds[d.id];
        final rows = msgRows.where((m) => m['order_id'] == orderId).toList();
        if (rows.isEmpty) continue;
        final messages = [
          for (final m in rows) DbMap.chatMessage(m, donorName: d.donorName, umkmName: d.umkmName),
        ];
        final mine = role == AppRole.umkm ? AppRole.umkm : AppRole.donor;
        chats.add(ChatThread(
          id: 'chat-${d.id}',
          txId: d.id,
          txType: d.isFidyah ? 'fidyah' : 'food',
          umkmId: d.umkmId,
          umkmName: d.umkmName,
          donorName: d.donorName,
          donorAvatarUrl: d.donorAvatarUrl.isEmpty ? null : d.donorAvatarUrl,
          umkmAvatarUrl: d.umkmAvatarUrl.isEmpty ? null : d.umkmAvatarUrl,
          unreadForDonor: mine == AppRole.donor ? messages.where((m) => !m.read && m.senderRole != mine).length : 0,
          unreadForUmkm: mine == AppRole.umkm ? messages.where((m) => !m.read && m.senderRole != mine).length : 0,
          messages: messages,
        ));
      }
      return chats;
    }
  }

  /// Pastikan akun UMKM punya baris toko (`umkm.owner_id = auth.uid()`).
  Future<String> ensureMyUmkm(UserProfile p) async {
    final existing = await _c.from('umkm').select('id').eq('owner_id', _uid).maybeSingle();
    if (existing != null) return existing['id'] as String;
    final row = await _c
        .from('umkm')
        .insert({
          'owner_id': _uid,
          'nama_umkm': p.storeName.isEmpty ? p.name : p.storeName,
          'pemilik': p.name,
          'kategori': p.category.isEmpty ? 'Masakan Rumahan' : p.category,
          'alamat': p.address,
          'area': p.city,
          'jam_buka': p.openHours,
          'no_hp': p.phone,
          'deskripsi': p.bio,
          'halal': p.halalCertified,
          'lat': ?p.storeLat,
          'lng': ?p.storeLng,
        })
        .select('id')
        .single();
    return row['id'] as String;
  }

  // ---------------------------------------------------------------- profil
  Future<void> updateProfile(UserProfile p) async {
    await _c.from('profiles').update({
      'nama_lengkap': p.name,
      'no_hp': p.phone,
      'kota': p.city,
      'alamat': p.address,
      'bio': p.bio,
      'jumlah_keluarga': p.householdSize,
    }).eq('id', _uid);
    if (p.role == AppRole.umkm && p.umkmId != null) {
      await _c.from('umkm').update({
        'nama_umkm': p.storeName,
        'pemilik': p.name,
        'kategori': p.category,
        'alamat': p.address,
        'area': p.city,
        'jam_buka': p.openHours,
        'no_hp': p.phone,
        'deskripsi': p.bio,
        'halal': p.halalCertified,
        'lat': ?p.storeLat,
        'lng': ?p.storeLng,
      }).eq('id', p.umkmId!);
    }
  }

  // ---------------------------------------------------------------- donasi & fidyah
  Future<void> createFoodDonation(Donation d) async {
    final row = await _c.rpc('create_food_donation', params: {
      'p_kode': d.id,
      'p_product_id': d.foodId,
      'p_porsi': d.portions,
      'p_jadwal': d.scheduledDate,
      'p_metode': d.paymentMethod,
      'p_catatan': DbMap.joinTarget(d.note, d.targetRecipientId),
    });
    _orderIds[d.id] = '${(row as Map)['id']}';
  }

  Future<void> createFidyah(Donation d, String phone) async {
    final row = await _c.rpc('create_fidyah', params: {
      'p_kode': d.id,
      'p_umkm_id': d.umkmId,
      'p_hari': d.fidyahDays,
      'p_orang': d.fidyahPeople,
      'p_tarif': d.ratePerDay,
      'p_nama': d.donorName,
      'p_hp': phone,
      'p_niat': d.niat,
      'p_metode': d.paymentMethod,
    });
    _orderIds[d.id] = '${(row as Map)['id']}';
  }

  Future<void> updateOrderStatus(String code, DonationStatus s) => _c.rpc('update_order_status', params: {
        'p_order': _orderIds[code],
        'p_status': DbMap.donationStatusToDb(s),
      });

  Future<void> completeOrderWithProof(
    String code, {
    required String photo,
    required String receivedBy,
    required String location,
    required String note,
  }) async {
    final url = await _uploadIfLocal(photo, bucket: 'proof-photos', name: code);
    await _c.rpc('complete_order_with_proof', params: {
      'p_order': _orderIds[code],
      'p_foto_url': url,
      'p_diterima_oleh': receivedBy,
      'p_lokasi': location,
      'p_catatan': note,
    });
  }

  Future<void> rateOrder(String code, int rating, String review) => _c.rpc('rate_order', params: {
        'p_order': _orderIds[code],
        'p_rating': rating,
        'p_ulasan': review,
      });

  // ---------------------------------------------------------------- produk
  Future<void> upsertProduct(FoodProduct p) async {
    final url = await _uploadIfLocal(p.image, bucket: 'product-images', name: p.id);
    final row = DbMap.productToDb(p)..['foto_url'] = url;
    await _c.from('products').upsert(row);
  }

  Future<void> deleteProduct(String id) => _c.from('products').delete().eq('id', id);

  // ---------------------------------------------------------------- permintaan
  Future<void> requestFood(FoodRequest r) async {
    final row = await _c.rpc('request_food_portions', params: {
      'p_kode': r.id,
      'p_kode_ambil': r.pickupCode,
      'p_product_id': r.foodId,
      'p_porsi': r.portions,
      'p_slot': r.pickupSlot,
      'p_catatan': r.note,
    });
    _requestIds[r.id] = '${(row as Map)['id']}';
  }

  Future<void> updateRequestStatus(String code, RequestStatus s, {String? reason}) =>
      _c.rpc('update_request_status', params: {
        'p_request': _requestIds[code],
        'p_status': DbMap.requestStatusToDb(s),
        'p_alasan': reason,
      });

  // ---------------------------------------------------------------- notifikasi & chat
  Future<void> markNotificationRead(String id) =>
      _c.from('notifications').update({'dibaca': true}).eq('id', id);

  Future<void> markAllNotificationsRead() =>
      _c.from('notifications').update({'dibaca': true}).eq('user_id', _uid).eq('dibaca', false);

  Future<ChatThread> ensureChatThread(
    String txCode,
    ChatChannelType channel,
    AppRole viewerRole,
  ) async {
    final res = await _c.rpc('get_or_create_chat', params: {
      'p_tx_code': txCode,
      'p_channel_type': channel.dbValue,
    });
    final map = Map<String, dynamic>.from(res as Map);
    final cid = '${map['id']}';
    final base = DbMap.chatThread(map, messages: const [], viewerRole: viewerRole);
    final msgRows = await _c.from('chat_messages').select().eq('chat_id', cid).order('created_at');
    final messages = [
      for (final m in msgRows)
        DbMap.chatMessage(
          m,
          donorName: base.donorName,
          umkmName: base.umkmName,
          beneficiaryName: base.beneficiaryName.isEmpty ? 'Penerima Manfaat' : base.beneficiaryName,
        ),
    ];
    return DbMap.chatThread(map, messages: messages, viewerRole: viewerRole);
  }

  Future<({ChatThread thread, ChatMessage message})> sendChatToThread({
    required String txCode,
    required ChatChannelType channel,
    required AppRole viewerRole,
    required String text,
    String? remoteChatId,
  }) async {
    ChatThread? thread;
    var chatId = remoteChatId;
    if (chatId == null || chatId.isEmpty) {
      thread = await ensureChatThread(txCode, channel, viewerRole);
      chatId = thread.remoteChatId ?? thread.id;
    }
    final res = await _c.rpc('send_chat_message', params: {
      'p_chat_id': chatId,
      'p_isi': text,
    });
    final row = Map<String, dynamic>.from(res as Map);
    final hydratedThread = thread ?? await ensureChatThread(txCode, channel, viewerRole);
    final msg = DbMap.chatMessage(
      row,
      donorName: hydratedThread.donorName,
      umkmName: hydratedThread.umkmName,
      beneficiaryName: hydratedThread.beneficiaryName.isEmpty ? 'Penerima Manfaat' : hydratedThread.beneficiaryName,
    );
    return (thread: hydratedThread, message: msg);
  }

  Future<void> markChatReadById(String chatId) => _c.rpc('mark_chat_read', params: {'p_chat_id': chatId});

  Future<void> sendChat(String code, AppRole sender, String text) => _c.from('chat_messages').insert({
        'order_id': _orderIds[code],
        'pengirim_id': _uid,
        'peran_pengirim': sender.dbValue,
        'isi': text,
      });

  Future<void> markChatRead(String code) => _c
      .from('chat_messages')
      .update({'dibaca': true})
      .eq('order_id', _orderIds[code] ?? '')
      .neq('pengirim_id', _uid);

  // ---------------------------------------------------------------- storage
  /// Unggah foto lokal (dari kamera/galeri) ke `<bucket>/<uid>/<name>.jpg`;
  /// aset bawaan atau URL dibiarkan apa adanya.
  Future<String?> _uploadIfLocal(String source, {required String bucket, required String name}) async {
    if (source.startsWith('http')) return source;
    if (source.startsWith('assets/') || source.isEmpty) return null;
    final path = '$_uid/$name-${DateTime.now().millisecondsSinceEpoch}.jpg';
    // XFile membaca file lokal (Android) maupun URL blob (web) dengan cara yang sama.
    final bytes = await XFile(source).readAsBytes();
    await _c.storage.from(bucket).uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(upsert: true, contentType: 'image/jpeg'),
        );
    return _c.storage.from(bucket).getPublicUrl(path);
  }
}
