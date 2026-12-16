import 'dart:math';

import 'package:image_picker/image_picker.dart' show XFile;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/utils/payout.dart';
import '../models/models.dart';
import 'supabase_mappers.dart';
import 'surabaya_directory.dart';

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
    this.vouchers = const [],
    this.reviews = const [],
    this.returnRequests = const [],
    this.communityPosts = const [],
    this.wishlistIds = const {},
    this.adminUsers = const [],
    this.adminAnalytics,
    this.umkmAnalytics,
    this.payoutSettings,
    this.payoutBatches = const [],
    this.bankAccounts = const {},
    this.walletBalances = const {},
    this.walletTransferredTotals = const {},
    this.ratings = const [],
    this.reports = const [],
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

  final List<Voucher> vouchers;
  final List<ProductReview> reviews;
  final List<ReturnRequest> returnRequests;
  final List<CommunityPost> communityPosts;
  final Set<String> wishlistIds;
  final List<AdminUserSummary> adminUsers;
  final AdminAnalyticsSummary? adminAnalytics;
  final UmkmAnalyticsSummary? umkmAnalytics;

  /// `null` bila tabel pencairan belum dipasang di server.
  final PayoutSettings? payoutSettings;
  final List<PayoutBatch> payoutBatches;
  final Map<String, VendorBankAccount> bankAccounts;
  final Map<String, int> walletBalances;
  final Map<String, int> walletTransferredTotals;

  /// Rating dua arah & laporan (tabel boleh belum dipasang → kosong).
  final List<TransactionRating> ratings;
  final List<UserReport> reports;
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
  Future<({
    List<Umkm> umkms,
    List<FoodProduct> products,
    List<Voucher> vouchers,
    List<ProductReview> reviews,
    List<CommunityPost> posts,
  })> loadPublicCatalog() async {
    final umkmRows = await _c.from('umkm').select().order('nama_umkm');
    final productRows = await _c.from('products').select().order('created_at', ascending: false);
    List<Voucher> vouchers = const [];
    List<ProductReview> reviews = const [];
    List<CommunityPost> posts = const [];
    try {
      final vRows = await _c.from('vouchers').select().eq('aktif', true).order('created_at');
      vouchers = [for (final r in vRows) DbMap.voucher(r)];
    } catch (_) {}
    try {
      final rRows = await _c.from('product_reviews').select().order('created_at', ascending: false).limit(100);
      reviews = [for (final r in rRows) DbMap.review(r)];
    } catch (_) {}
    try {
      final cRows = await _c.from('community_posts').select().order('created_at', ascending: false).limit(50);
      posts = [for (final r in cRows) DbMap.communityPost(r)];
    } catch (_) {}
    return (
      umkms: [for (final r in umkmRows) DbMap.umkm(r)],
      products: [for (final r in productRows) DbMap.product(r)],
      vouchers: vouchers,
      reviews: reviews,
      posts: posts,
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

    List<Voucher> vouchers = const [];
    List<ProductReview> reviews = const [];
    List<ReturnRequest> returnRequests = const [];
    List<CommunityPost> communityPosts = const [];
    Set<String> wishlistIds = const {};
    List<AdminUserSummary> adminUsers = const [];
    AdminAnalyticsSummary? adminAnalytics;
    UmkmAnalyticsSummary? umkmAnalytics;

    try {
      final vRows = await _c.from('vouchers').select().order('created_at', ascending: false);
      vouchers = [for (final r in vRows) DbMap.voucher(r)];
    } catch (_) {}
    try {
      final revRows = await _c.from('product_reviews').select().order('created_at', ascending: false).limit(100);
      reviews = [for (final r in revRows) DbMap.review(r)];
    } catch (_) {}
    try {
      final retRows = await _c.from('return_requests').select().order('created_at', ascending: false).limit(100);
      returnRequests = [for (final r in retRows) DbMap.returnRequest(r)];
    } catch (_) {}
    try {
      final postRows = await _c.from('community_posts').select().order('created_at', ascending: false).limit(60);
      communityPosts = [for (final r in postRows) DbMap.communityPost(r)];
    } catch (_) {}
    try {
      final wRows = await _c.from('wishlists').select('product_id').eq('user_id', _uid);
      wishlistIds = {for (final r in wRows) '${r['product_id']}'};
    } catch (_) {}

    if (role == AppRole.admin) {
      try {
        final profRows = await _c.from('profiles').select().order('created_at', ascending: false).limit(200);
        adminUsers = [for (final r in profRows) DbMap.adminUser(r)];
      } catch (_) {}
      try {
        final sum = await _c.rpc('get_admin_dashboard_summary');
        if (sum is Map) adminAnalytics = DbMap.adminAnalytics(Map<String, dynamic>.from(sum));
      } catch (_) {}
    }

    if (role == AppRole.umkm && myUmkmId != null) {
      try {
        final sum = await _c.rpc('get_umkm_analytics_summary', params: {'p_umkm_id': myUmkmId});
        if (sum is Map) umkmAnalytics = DbMap.umkmAnalytics(Map<String, dynamic>.from(sum));
      } catch (_) {}
    }

    // Dompet & pencairan (tabel boleh belum dipasang → dilewati tanpa galat).
    // Bila pengaturan belum ada di server, server juga belum memungut pajak →
    // klien ikut 0% agar yang ditampilkan & ditagih sama dengan yang dicatat server.
    PayoutSettings? payoutSettings = const PayoutSettings(restaurantTaxPercent: 0, adminVatPercent: 0);
    List<PayoutBatch> payoutBatches = const [];
    Map<String, VendorBankAccount> bankAccounts = const {};
    Map<String, int> walletBalances = const {};
    Map<String, int> walletTransferredTotals = const {};
    try {
      final row = await _c.from('pengaturan_pencairan').select().eq('id', 1).maybeSingle();
      if (row != null) payoutSettings = DbMap.payoutSettings(row);
    } catch (_) {}
    try {
      final bRows = await _c.from('pencairan_batch').select().order('created_at', ascending: false).limit(200);
      payoutBatches = [for (final r in bRows) DbMap.payoutBatch(r, umkms: umkmById)];
    } catch (_) {}
    try {
      final wRows = await _c.from('dompet_umkm').select();
      bankAccounts = {for (final r in wRows) '${r['umkm_id']}': DbMap.bankAccount(r)};
      walletBalances = {
        for (final r in wRows) '${r['umkm_id']}': (r['saldo'] as num?)?.round() ?? 0,
      };
      walletTransferredTotals = {
        for (final r in wRows) '${r['umkm_id']}': (r['total_ditransfer'] as num?)?.round() ?? 0,
      };
    } catch (_) {}

    List<TransactionRating> ratings = const [];
    List<UserReport> reports = const [];
    try {
      final rRows = await _c.from('penilaian_transaksi').select().order('updated_at', ascending: false).limit(300);
      ratings = [for (final r in rRows) DbMap.rating(r)];
    } catch (_) {}
    try {
      final lRows = await _c.from('laporan_pengguna').select().order('created_at', ascending: false).limit(200);
      reports = [for (final r in lRows) DbMap.report(r)];
    } catch (_) {}

    return RemoteSnapshot(
      ratings: ratings,
      reports: reports,
      payoutSettings: payoutSettings,
      payoutBatches: payoutBatches,
      bankAccounts: bankAccounts,
      walletBalances: walletBalances,
      walletTransferredTotals: walletTransferredTotals,
      umkms: umkms,
      products: [for (final r in productRows) DbMap.product(r)],
      donations: donations,
      requests: requests,
      chats: chats,
      notifications: [for (final r in notifRows) DbMap.notification(r, role)],
      orderIdByCode: Map.of(_orderIds),
      requestIdByCode: Map.of(_requestIds),
      myUmkmId: myUmkmId,
      vouchers: vouchers,
      reviews: reviews,
      returnRequests: returnRequests,
      communityPosts: communityPosts,
      wishlistIds: wishlistIds,
      adminUsers: adminUsers,
      adminAnalytics: adminAnalytics,
      umkmAnalytics: umkmAnalytics,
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
    final prof = await _c.from('profiles').select('role').eq('id', _uid).maybeSingle();
    if (prof?['role'] != 'umkm') return '';
    final coords = (p.storeLat != null && p.storeLng != null)
        ? (lat: p.storeLat!, lng: p.storeLng!)
        : SurabayaDirectory.coordsForCity(p.city);
    final avatarUrl = (p.avatarUrl != null && p.avatarUrl!.startsWith('http')) ? p.avatarUrl : null;
    final existing = await _c.from('umkm').select('id, lat, lng, foto_url').eq('owner_id', _uid).maybeSingle();
    if (existing != null) {
      final patch = <String, dynamic>{};
      if ((existing['lat'] == null || existing['lng'] == null) && coords != null) {
        patch['lat'] = coords.lat;
        patch['lng'] = coords.lng;
      }
      final existingFoto = existing['foto_url'] as String?;
      if ((existingFoto == null || existingFoto.isEmpty) && avatarUrl != null) {
        patch['foto_url'] = avatarUrl;
      }
      if (patch.isNotEmpty) {
        try {
          await _c.from('umkm').update(patch).eq('id', existing['id'] as String);
        } catch (_) {}
      }
      return existing['id'] as String;
    }
    final baseRow = <String, dynamic>{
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
      'foto_url': ?avatarUrl,
      'lat': ?coords?.lat,
      'lng': ?coords?.lng,
    };
    try {
      final row = await _c
          .from('umkm')
          .insert({
            ...baseRow,
            'is_online': true,
            'terakhir_aktif': DateTime.now().toUtc().toIso8601String(),
          })
          .select('id')
          .single();
      return row['id'] as String;
    } on PostgrestException catch (e) {
      if (e.code != 'PGRST204') rethrow;
      final row = await _c.from('umkm').insert(baseRow).select('id').single();
      return row['id'] as String;
    }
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
  Future<String> uploadPaymentProof(String source, String code) async {
    final url = await _uploadIfLocal(source, bucket: 'payment-proofs', name: code);
    return url ?? source;
  }

  Future<void> createFoodDonation(Donation d) async {
    String? proofUrl;
    if (d.paymentProofUrl.isNotEmpty) {
      proofUrl = await _uploadIfLocal(d.paymentProofUrl, bucket: 'payment-proofs', name: d.id) ?? d.paymentProofUrl;
    }
    final common = <String, dynamic>{
      'p_kode': d.id,
      'p_product_id': d.foodId,
      'p_porsi': d.portions,
      'p_jadwal': d.scheduledDate,
      'p_metode': d.paymentMethod,
      'p_catatan': DbMap.joinTarget(d.note, d.targetRecipientId),
      'p_alamat_penerima': d.deliveryAddress.isEmpty ? null : d.deliveryAddress,
      'p_kurir': d.courier,
      'p_kode_voucher': d.voucherCode.isEmpty ? null : d.voucherCode,
      'p_diskon': d.discountAmount,
      'p_mata_uang': d.currency,
      'p_gateway_ref': d.gatewayRef.isEmpty ? null : d.gatewayRef,
      'p_bukti_bayar_url': proofUrl,
      'p_catatan_bayar': d.paymentNote.isEmpty ? null : d.paymentNote,
    };
    // v4: + pajak restoran & PPN biaya admin (server memvalidasi tarifnya).
    try {
      final row = await _c.rpc('create_food_donation_v4', params: {
        ...common,
        'p_ongkir': d.shippingFee,
        'p_biaya_layanan': d.serviceFee,
        'p_jarak_km': d.distanceKm,
        'p_pajak_resto': d.foodTax,
        'p_pajak_ppn': d.adminTax,
      });
      _orderIds[d.id] = '${(row as Map)['id']}';
      return;
    } on PostgrestException catch (e) {
      if (e.code != 'PGRST202') rethrow; // v4 belum dipasang → pakai v3
    }
    // v3: ongkir per jarak & berat + biaya layanan tersimpan terpisah.
    // (Pajak, bila ada, digabung ke biaya layanan agar total yang dibayar tetap sama.)
    try {
      final row = await _c.rpc('create_food_donation_v3', params: {
        ...common,
        'p_ongkir': d.shippingFee,
        'p_biaya_layanan': d.serviceFee + d.foodTax + d.adminTax,
        'p_jarak_km': d.distanceKm,
      });
      _orderIds[d.id] = '${(row as Map)['id']}';
      return;
    } on PostgrestException catch (e) {
      if (e.code != 'PGRST202') rethrow; // v3 belum dipasang → pakai v2
    }
    try {
      // v2 tidak punya kolom biaya layanan: digabung ke ongkir agar total yang dibayar tetap sama.
      final row = await _c.rpc('create_food_donation_v2', params: {
        ...common,
        'p_ongkir': d.shippingFee + d.serviceFee + d.foodTax + d.adminTax,
      });
      _orderIds[d.id] = '${(row as Map)['id']}';
      return;
    } on PostgrestException catch (e) {
      if (e.code != 'PGRST202') rethrow; // v2 juga belum ada → versi paling awal
    }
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
    String? proofUrl;
    if (d.paymentProofUrl.isNotEmpty) {
      proofUrl = await _uploadIfLocal(d.paymentProofUrl, bucket: 'payment-proofs', name: d.id) ?? d.paymentProofUrl;
    }
    try {
      final row = await _c.rpc('create_fidyah_v2', params: {
        'p_kode': d.id,
        'p_umkm_id': d.umkmId,
        'p_hari': d.fidyahDays,
        'p_orang': d.fidyahPeople,
        'p_tarif': d.ratePerDay,
        'p_nama': d.donorName,
        'p_hp': phone,
        'p_niat': d.niat,
        'p_metode': d.paymentMethod,
        'p_bukti_bayar_url': proofUrl,
        'p_catatan_bayar': d.paymentNote.isEmpty ? null : d.paymentNote,
      });
      _orderIds[d.id] = '${(row as Map)['id']}';
    } on PostgrestException catch (e) {
      if (e.code != 'PGRST202') rethrow;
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
  }

  Future<void> submitPaymentProof(
    String orderCode, {
    required String proofSource,
    String note = '',
  }) async {
    final orderId = _orderIds[orderCode];
    if (orderId == null) {
      throw StateError('Transaksi belum tersinkronisasi ke server.');
    }
    final url = await uploadPaymentProof(proofSource, orderCode);
    await _c.rpc('submit_payment_proof', params: {
      'p_order': orderId,
      'p_bukti_bayar_url': url,
      'p_catatan_bayar': note.trim().isEmpty ? null : note.trim(),
    });
  }

  Future<void> updateOrderStatus(String code, DonationStatus s) => _c.rpc('update_order_status', params: {
        'p_order': _orderIds[code],
        'p_status': DbMap.donationStatusToDb(s),
      });

  Future<void> completeOrderWithProof(
    String code, {
    required String photo,
    List<String> photos = const [],
    required String receivedBy,
    required String location,
    required String note,
  }) async {
    final sources = <String>[];
    final seen = <String>{};
    for (final s in [if (photos.isNotEmpty) ...photos else photo]) {
      final trimmed = s.trim();
      if (trimmed.isNotEmpty && seen.add(trimmed)) sources.add(trimmed);
    }

    final uploaded = <String>[];
    for (var i = 0; i < sources.length; i++) {
      final url = await _uploadIfLocal(sources[i], bucket: 'proof-photos', name: '$code-$i');
      if (url != null && url.isNotEmpty) uploaded.add(url);
    }

    final primaryUrl = uploaded.isNotEmpty ? uploaded.first : null;
    try {
      await _c.rpc('complete_order_with_proof', params: {
        'p_order': _orderIds[code],
        'p_foto_url': primaryUrl,
        'p_foto_urls': uploaded,
        'p_diterima_oleh': receivedBy,
        'p_lokasi': location,
        'p_catatan': note,
      });
    } on PostgrestException catch (e) {
      if (e.code != 'PGRST202') rethrow;
      await _c.rpc('complete_order_with_proof', params: {
        'p_order': _orderIds[code],
        'p_foto_url': primaryUrl,
        'p_diterima_oleh': receivedBy,
        'p_lokasi': location,
        'p_catatan': note,
      });
    }
  }

  Future<void> rateOrder(String code, int rating, String review) => _c.rpc('rate_order', params: {
        'p_order': _orderIds[code],
        'p_rating': rating,
        'p_ulasan': review,
      });

  /// Rating dua arah setelah transaksi selesai (`beri_penilaian`). Bila fungsi belum
  /// dipasang di server, rating Donatur → UMKM tetap disimpan lewat `rate_order` lama.
  Future<void> giveRating(String code, AppRole from, AppRole to, int stars, String review, List<String> tags) async {
    try {
      await _c.rpc('beri_penilaian', params: {
        'p_kode': code,
        'p_peran_pemberi': from.dbValue,
        'p_peran_dinilai': to.dbValue,
        'p_bintang': stars,
        'p_ulasan': review,
        'p_tag': tags,
      });
    } on PostgrestException catch (e) {
      if (e.code != 'PGRST202' || from != AppRole.donor || to != AppRole.umkm) rethrow;
      await rateOrder(code, stars, review);
    }
  }

  /// Kirim laporan pengguna ke Admin (`kirim_laporan`).
  Future<void> submitReport(UserReport r) => _c.rpc('kirim_laporan', params: {
        'p_kode': r.id,
        'p_kode_transaksi': r.txId,
        'p_peran_pelapor': r.reporterRole.dbValue,
        'p_peran_terlapor': r.reportedRole.dbValue,
        'p_kategori': r.category,
        'p_deskripsi': r.description,
      });

  /// Admin menindaklanjuti laporan (`admin_tindak_laporan`).
  Future<void> adminUpdateReport(UserReport r, ReportStatus status, String note) =>
      _c.rpc('admin_tindak_laporan', params: {
        'p_kode': r.id,
        'p_status': status.db,
        'p_catatan': note,
      });

  // ---------------------------------------------------------------- produk
  Future<void> upsertProduct(FoodProduct p) async {
    final url = await _uploadIfLocal(p.image, bucket: 'product-images', name: p.id);
    final row = DbMap.productToDb(p)..['foto_url'] = url;
    final sanitizedGallery = <String>{
      for (final g in p.galleryImages)
        if (g == p.image && url != null)
          url
        else if (g.startsWith('http') || g.startsWith('assets/'))
          g,
    }.toList();
    if (url != null) {
      row['galeri_url'] = sanitizedGallery.isEmpty ? [url] : sanitizedGallery;
    } else {
      row['galeri_url'] = const <String>[];
    }
    try {
      await _c.from('products').upsert(row);
    } on PostgrestException catch (e) {
      // Kolom `berat_gram` belum ada (migrasi ongkir belum dijalankan) → simpan tanpa berat.
      if (e.code != 'PGRST204' || !e.message.contains('berat_gram')) rethrow;
      await _c.from('products').upsert(row..remove('berat_gram'));
    }
  }

  // ---------------------------------------------------------------- status online vendor
  /// Nyalakan / matikan status Online toko milik akun ini & catat tanda aktif.
  Future<void> setStoreOnline(String umkmId, bool online) => _c.from('umkm').update({
        'is_online': online,
        'terakhir_aktif': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', umkmId);

  /// Tanda "aplikasi penjual masih terbuka" (dikirim berkala selama Online).
  Future<void> touchStoreActive(String umkmId) => _c.from('umkm').update({
        'terakhir_aktif': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', umkmId);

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

  Future<List<ChatContact>> loadChatContacts() async {
    final res = await _c.rpc('get_chat_contacts');
    final list = (res as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? [];
    return [for (final r in list) DbMap.chatContact(r)];
  }

  Future<ChatThread> ensureDirectChat({
    String? targetUserId,
    String? umkmId,
    required AppRole viewerRole,
  }) async {
    final res = await _c.rpc('get_or_create_direct_chat', params: {
      'p_target_user_id': targetUserId,
      'p_umkm_id': umkmId,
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
    ChatThread? existingThread,
  }) async {
    ChatThread? thread = existingThread;
    var chatId = remoteChatId;
    if (chatId == null || chatId.isEmpty) {
      if (txCode.startsWith('DM-')) {
        throw StateError('Ruang chat langsung belum terhubung ke server.');
      }
      thread = await ensureChatThread(txCode, channel, viewerRole);
      chatId = thread.remoteChatId ?? thread.id;
    }
    final res = await _c.rpc('send_chat_message', params: {
      'p_chat_id': chatId,
      'p_isi': text,
    });
    final row = Map<String, dynamic>.from(res as Map);
    final hydratedThread = (txCode.startsWith('DM-') && thread != null)
        ? thread
        : await ensureChatThread(txCode, channel, viewerRole);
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
  /// Unggah foto lokal (dari kamera/galeri) ke `<bucket>/<uid>/<name>.<ext>`;
  /// aset bawaan atau URL dibiarkan apa adanya.
  Future<String?> _uploadIfLocal(String source, {required String bucket, required String name}) async {
    if (source.startsWith('http')) return source;
    if (source.startsWith('assets/') || source.isEmpty) return null;
    final lower = source.toLowerCase();
    final (ext, mime) = lower.endsWith('.png')
        ? ('png', 'image/png')
        : lower.endsWith('.webp')
            ? ('webp', 'image/webp')
            : ('jpg', 'image/jpeg');
    final path = '$_uid/$name-${DateTime.now().millisecondsSinceEpoch}.$ext';
    // XFile membaca file lokal (Android) maupun URL blob (web) dengan cara yang sama.
    final bytes = await XFile(source).readAsBytes();
    await _c.storage.from(bucket).uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(upsert: true, contentType: mime),
        );
    return _c.storage.from(bucket).getPublicUrl(path);
  }

  // ---------------------------------------------------------------- e-commerce: wishlist, ulasan, retur, komunitas, analitik
  Future<void> toggleWishlist(String productId, bool add) async {
    if (add) {
      await _c.from('wishlists').upsert({'user_id': _uid, 'product_id': productId}, onConflict: 'user_id,product_id');
    } else {
      await _c.from('wishlists').delete().eq('user_id', _uid).eq('product_id', productId);
    }
  }

  Future<void> submitReview(ProductReview r) async {
    await _c.from('product_reviews').insert({
      'product_id': r.productId,
      'umkm_id': r.umkmId,
      'user_id': _uid,
      'nama_pengulas': r.authorName,
      'rating': r.rating,
      'komentar': r.comment,
      'foto_url': r.photoUrl.isEmpty ? null : r.photoUrl,
      'terverifikasi': true,
    });
  }

  Future<void> submitReturnRequest(ReturnRequest req) async {
    await _c.from('return_requests').insert({
      'kode': req.code,
      'order_id': _orderIds[req.orderCode],
      'order_kode': req.orderCode,
      'user_id': _uid,
      'nama_pemohon': req.requesterName,
      'alasan': req.reason,
      'detail': req.detail,
      'solusi_diminta': req.requestedSolution,
      'status': req.status,
    });
  }

  Future<void> createCommunityPost(CommunityPost post) async {
    await _c.from('community_posts').insert({
      'user_id': _uid,
      'nama_penulis': post.authorName,
      'peran_penulis': post.authorRole.dbValue,
      'judul': post.title,
      'isi': post.body,
      'tag': post.tag,
      'foto_url': post.photoUrl.isEmpty ? null : post.photoUrl,
    });
  }

  Future<void> likeCommunityPost(String postId) async {
    await _c.rpc('like_community_post', params: {'p_post_id': postId});
  }

  Future<void> logAnalyticsEvent(
    String eventType, {
    String pagePath = '',
    String? productId,
    int orderValue = 0,
    Map<String, dynamic> metadata = const {},
  }) async {
    try {
      await _c.from('analytics_events').insert({
        'event_type': eventType,
        'user_id': _c.auth.currentUser?.id,
        'session_id': 'app-session',
        'page_path': pagePath,
        'product_id': productId,
        'order_value': orderValue,
        'metadata': metadata,
      });
    } catch (_) {}
  }

  // ---------------------------------------------------------------- admin
  Future<void> adminUpdateOrderLogistics(
    String orderCode, {
    required DonationStatus status,
    String? courier,
    String? trackingNumber,
  }) async {
    final orderId = _orderIds[orderCode];
    if (orderId == null) return;
    await _c.rpc('admin_update_order_logistics', params: {
      'p_order': orderId,
      'p_status': DbMap.donationStatusToDb(status),
      'p_kurir': courier,
      'p_nomor_resi': trackingNumber,
    });
  }

  Future<void> adminConfirmPayment(
    String orderCode, {
    required bool approved,
    String reason = '',
  }) async {
    final orderId = _orderIds[orderCode];
    if (orderId == null) return;
    await _c.rpc('admin_confirm_payment', params: {
      'p_order': orderId,
      'p_approved': approved,
      'p_alasan': reason.trim().isEmpty ? null : reason.trim(),
    });
  }

  /// Konfirmasi pembayaran oleh pemilik warung (UMKM) atas pesanan tokonya sendiri.
  Future<void> umkmConfirmPayment(
    String orderCode, {
    required bool approved,
    String reason = '',
  }) async {
    final orderId = _orderIds[orderCode];
    if (orderId == null) return;
    try {
      await _c.rpc('umkm_confirm_payment', params: {
        'p_order': orderId,
        'p_approved': approved,
        'p_alasan': reason.trim().isEmpty ? null : reason.trim(),
      });
    } on PostgrestException catch (e) {
      if (e.code != 'PGRST202') rethrow;
      // Fungsi server belum dipasang: jangan pura-pura berhasil, beri pesan yang jelas.
      throw const PostgrestException(
        code: 'PGRST202',
        message: 'Fitur ACC pembayaran oleh warung belum aktif di server. '
            'Jalankan migrasi 20261216100000_umkm_konfirmasi_pembayaran.sql di Supabase, '
            'atau minta Admin yang mengonfirmasi.',
      );
    }
  }

  // ---------------------------------------------------------------- pencairan dana vendor
  /// Admin menjalankan pencairan harian sekarang (juga dijalankan otomatis oleh pg_cron).
  Future<void> runDailyPayout() => _c.rpc('jalankan_pencairan_harian');

  /// MODE UJI: vendor mengeklaim dana tokonya sendiri. `null` = belum ada dana yang bisa diklaim.
  Future<String?> claimPayout() async => (await _c.rpc('umkm_klaim_pencairan')) as String?;

  Future<void> setPayoutTestMode(bool on) => _c.rpc('admin_atur_mode_uji', params: {'p_aktif': on});

  Future<void> markPayoutTransferred(String batchId, {String note = ''}) =>
      _c.rpc('admin_tandai_pencairan_ditransfer', params: {
        'p_batch': batchId,
        'p_catatan': note.isEmpty ? null : note,
      });

  Future<void> updatePayoutSettings(PayoutSettings s) =>
      _c.rpc('admin_atur_pencairan', params: DbMap.payoutSettingsToDb(s));

  /// Pencairan dana langsung dari Saldo Rekening Shareasa milik UMKM.
  Future<PayoutBatch?> umkmWithdrawFunds({int? amount, String note = ''}) async {
    final res = await _c.rpc('umkm_cairkan_dana', params: {
      'p_jumlah': amount,
      'p_catatan': note.trim().isEmpty ? null : note.trim(),
    });
    if (res is Map) {
      return DbMap.payoutBatch(Map<String, dynamic>.from(res));
    }
    return null;
  }

  Future<void> setBankAccount(String umkmId, VendorBankAccount a) =>
      _c.rpc('umkm_atur_rekening', params: {
        'p_umkm': umkmId,
        'p_bank': a.bankName.trim(),
        'p_nomor': a.accountNumber.trim(),
        'p_atas_nama': a.accountHolder.trim(),
      });

  Future<void> adminUpsertVoucher(Voucher v) => _c.from('vouchers').upsert(DbMap.voucherToDb(v));

  Future<void> adminDeleteVoucher(String id) => _c.from('vouchers').delete().eq('id', id);

  Future<void> adminUpdateReturnStatus(String id, String status, String adminNote) =>
      _c.from('return_requests').update({'status': status, 'catatan_admin': adminNote}).eq('id', id);

  Future<void> adminToggleUmkmVerified(String umkmId, bool verified) =>
      _c.from('umkm').update({'terverifikasi': verified}).eq('id', umkmId);

  Future<void> adminToggleUserVerified(String userId, bool verified) =>
      _c.from('profiles').update({'terverifikasi': verified}).eq('id', userId);

  Future<void> adminDeleteReview(String id) => _c.from('product_reviews').delete().eq('id', id);

  Future<void> adminDeleteCommunityPost(String id) => _c.from('community_posts').delete().eq('id', id);
}
