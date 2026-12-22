import '../../core/utils/formatters.dart';
import '../../core/utils/payout.dart';
import '../models/models.dart';
import 'surabaya_directory.dart';

/// Pemetaan baris tabel Supabase ↔ model aplikasi.
///
/// Nama kolom mengikuti skema berbahasa Indonesia yang sudah ada
/// (`umkm.nama_umkm`, `products.nama_produk`, dst.) dan migrasi
/// `supabase/migrations/20261129120000_shareasa_prototype_schema.sql`.
abstract final class DbMap {
  // ------------------------------------------------------------ status donasi
  static const _donationStatusDb = {
    DonationStatus.pending: 'pending',
    DonationStatus.accepted: 'diterima',
    DonationStatus.preparing: 'diproses',
    DonationStatus.ready: 'siap',
    DonationStatus.completed: 'disalurkan',
    DonationStatus.cancelled: 'dibatalkan',
  };

  static String donationStatusToDb(DonationStatus s) => _donationStatusDb[s]!;

  static DonationStatus donationStatusFromDb(String? s) => switch (s) {
        'diterima' || 'dibayar' => DonationStatus.accepted,
        'diproses' => DonationStatus.preparing,
        'siap' => DonationStatus.ready,
        'disalurkan' => DonationStatus.completed,
        'dibatalkan' => DonationStatus.cancelled,
        _ => DonationStatus.pending,
      };

  // ------------------------------------------------------------ status permintaan
  static const _requestStatusDb = {
    RequestStatus.submitted: 'diajukan',
    RequestStatus.approved: 'disetujui',
    RequestStatus.ready: 'siap',
    RequestStatus.received: 'diterima',
    RequestStatus.rejected: 'ditolak',
  };

  static String requestStatusToDb(RequestStatus s) => _requestStatusDb[s]!;

  static RequestStatus requestStatusFromDb(String? s) => _requestStatusDb.entries
      .firstWhere((e) => e.value == s, orElse: () => const MapEntry(RequestStatus.submitted, 'diajukan'))
      .key;

  // ------------------------------------------------------------ helper
  static String _s(Object? v, [String fallback = '']) => v == null ? fallback : '$v';
  static int _i(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
  static double _d(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
  static bool _b(Object? v) => v == true;

  static String _when(Object? iso) {
    final t = DateTime.tryParse(_s(iso));
    return t == null ? '-' : formatDateTime(t.toLocal());
  }

  static String defaultFoodImage(String category) => switch (category) {
        'Sayur & Lauk' || 'Pecel & Rawon' || 'Warung Prasmanan' => 'assets/images/food/food_sayur_lodeh.svg',
        'Roti & Kue' || 'Roti dan Kue' => 'assets/images/food/food_roti_kue.svg',
        'Sarapan' || 'Mie & Bakso' || 'Mie Ayam' || 'Bakso & Mie Ayam' => 'assets/images/food/food_bubur_ayam.svg',
        'Nasi Campur' || 'Nasi Padang' => 'assets/images/food/food_nasi_kuning.svg',
        _ => 'assets/images/food/food_nasi_ayam.svg',
      };

  // ------------------------------------------------------------ umkm
  static Umkm umkm(Map<String, dynamic> r) {
    final category = _s(r['kategori'], 'Masakan Rumahan');
    final address = _s(r['alamat']);
    return Umkm(
      id: _s(r['id']),
      name: _s(r['nama_umkm'], 'UMKM'),
      owner: _s(r['pemilik']),
      category: category,
      address: address,
      area: _s(r['area'], address),
      rating: _d(r['rating']),
      totalDistributed: _i(r['total_tersalurkan']),
      openHours: _s(r['jam_buka']),
      phone: _s(r['no_hp']),
      verified: _b(r['terverifikasi']),
      halal: _b(r['halal']),
      lat: (r['lat'] as num?)?.toDouble(),
      lng: (r['lng'] as num?)?.toDouble(),
      description: _s(r['deskripsi']),
      image: _s(r['foto_url']).isEmpty ? defaultFoodImage(category) : _s(r['foto_url']),
      isOnline: r['is_online'] == true,
      lastActiveAt: DateTime.tryParse(_s(r['terakhir_aktif']))?.toLocal(),
      ownerId: r['owner_id'] as String?,
    );
  }

  static List<String> _strList(Object? v) {
    if (v is List) return [for (final e in v) '$e'].where((s) => s.isNotEmpty).toList();
    return const [];
  }

  static Map<String, String> _strMap(Object? v) {
    if (v is Map) return {for (final e in v.entries) '${e.key}': '${e.value}'};
    return const {};
  }

  // ------------------------------------------------------------ produk
  static FoodProduct product(Map<String, dynamic> r) {
    final category = _s(r['kategori'], 'Nasi Box');
    final primaryImg = _s(r['foto_url']).isEmpty ? defaultFoodImage(category) : _s(r['foto_url']);
    final gallery = _strList(r['galeri_url']);
    return FoodProduct(
      id: _s(r['id']),
      umkmId: _s(r['umkm_id']),
      name: _s(r['nama_produk']),
      category: category,
      dietary: _s(r['label_diet'], 'Halal'),
      pricePerPortion: _i(r['harga']),
      stockAvailable: _i(r['stok']),
      dailyQuota: _i(r['kuota_harian']),
      fundedPortions: _i(r['porsi_didanai']),
      targetPortions: _i(r['target_porsi']),
      isAvailable: r['tersedia'] != false,
      cookingTime: _s(r['waktu_masak']),
      expiryTime: _s(r['batas_layak']),
      pickupWindow: _s(r['jam_ambil']),
      description: _s(r['deskripsi']),
      image: primaryImg,
      galleryImages: gallery.isEmpty ? [primaryImg] : gallery,
      videoUrl: _s(r['video_url']),
      specs: _strMap(r['spesifikasi']),
      weightGrams: _i(r['berat_gram']) > 0 ? _i(r['berat_gram']) : FoodProduct.defaultWeightGrams,
    );
  }

  /// Kolom yang boleh ditulis UMKM pemilik / Admin (RLS `products`).
  static Map<String, dynamic> productToDb(FoodProduct p) => {
        'id': p.id,
        'umkm_id': p.umkmId,
        'nama_produk': p.name,
        'kategori': p.category,
        'label_diet': p.dietary,
        'harga': p.pricePerPortion,
        'stok': p.stockAvailable,
        'kuota_harian': p.dailyQuota,
        'target_porsi': p.targetPortions,
        'tersedia': p.isAvailable,
        'waktu_masak': p.cookingTime,
        'batas_layak': p.expiryTime,
        'jam_ambil': p.pickupWindow,
        'deskripsi': p.description,
        'foto_url': p.image.startsWith('http') ? p.image : null,
        'galeri_url': p.galleryImages,
        'video_url': p.videoUrl.isEmpty ? null : p.videoUrl,
        'spesifikasi': p.specs,
        'berat_gram': p.weightGrams,
      };

  // ------------------------------------------------------------ donasi / fidyah
  /// Lembaga tujuan disimpan di baris terakhir `orders.catatan` (tanpa kolom baru).
  static const targetPrefix = 'Tujuan penyaluran: ';

  static String joinTarget(String note, String targetRecipientId) {
    final target = SurabayaDirectory.recipientById(targetRecipientId);
    if (target == null) return note;
    final line = '$targetPrefix${target.name}';
    return note.trim().isEmpty ? line : '${note.trim()}\n$line';
  }

  /// Kebalikan [joinTarget]: memisahkan catatan donatur dan id lembaga tujuan.
  static (String note, String targetId) splitTarget(String raw) {
    final lines = raw.split('\n');
    if (lines.isNotEmpty && lines.last.startsWith(targetPrefix)) {
      final target = SurabayaDirectory.recipientByName(lines.last.substring(targetPrefix.length).trim());
      if (target != null) return (lines.sublist(0, lines.length - 1).join('\n').trim(), target.id);
    }
    return (raw, '');
  }

  static Donation donation(
    Map<String, dynamic> r, {
    Map<String, Umkm> umkms = const {},
    Map<String, dynamic>? counterparts,
  }) {
    final umkm = umkms[_s(r['umkm_id'])];
    final status = donationStatusFromDb(_s(r['status']));
    final steps = (r['linimasa'] as List?) ?? const [];
    final hasProof = _s(r['diterima_oleh']).isNotEmpty;
    final fidyah = r['jenis'] == 'fidyah';
    final (note, targetId) = splitTarget(_s(r['catatan']));
    final target = SurabayaDirectory.recipientById(targetId);
    final cp = counterparts ?? const <String, dynamic>{};
    return Donation(
      id: _s(r['kode'], _s(r['id'])),
      type: fidyah ? DonationType.fidyah : DonationType.food,
      mode: r['mode'] == 'donasi_langsung' ? DonationMode.directFood : DonationMode.umkmSponsor,
      foodId: r['product_id'] as String?,
      foodName: _s(r['nama_makanan'], '-'),
      umkmId: _s(r['umkm_id']),
      umkmName: umkm?.name ?? _s(cp['umkm_name'], '-'),
      donorName: _s(cp['donor_name'], _s(r['nama_donatur'], 'Donatur')),
      donorAvatarUrl: _s(cp['donor_avatar']),
      umkmAvatarUrl: _s(cp['umkm_avatar']),
      beneficiaryName: _s(cp['beneficiary_name']),
      beneficiaryAvatarUrl: _s(cp['beneficiary_avatar']),
      portions: _i(r['jumlah']),
      unitPrice: _i(r['harga_satuan']),
      totalAmount: _i(r['total_harga']),
      paymentMethod: _s(r['metode_bayar'], '-'),
      status: status,
      createdAt: _when(r['created_at']),
      scheduledDate: _s(r['jadwal'], '-'),
      note: note,
      targetRecipientId: targetId,
      fidyahDays: _i(r['fidyah_hari']),
      fidyahPeople: _i(r['fidyah_orang']),
      ratePerDay: _i(r['tarif_per_hari']),
      niat: _s(r['niat']),
      isSimulated: r['status_bayar'] == 'simulasi',
      courier: _s(r['kurir'], 'Relawan Shareasa'),
      shippingFee: _i(r['ongkir']),
      serviceFee: _i(r['biaya_layanan']),
      distanceKm: (r['jarak_km'] as num?)?.toDouble(),
      trackingNumber: _s(r['nomor_resi']),
      deliveryAddress: _s(r['alamat_penerima']),
      voucherCode: _s(r['kode_voucher']),
      discountAmount: _i(r['diskon']),
      currency: _s(r['mata_uang'], 'IDR'),
      gatewayRef: _s(r['gateway_ref']),
      paymentProofUrl: _s(r['bukti_bayar_url']),
      paymentNote: _s(r['catatan_bayar']),
      paymentStatusDb: _s(r['status_bayar'], 'simulasi'),
      paymentUploadedAt: _when(r['waktu_unggah_bayar']),
      paymentConfirmedAt: _when(r['waktu_konfirmasi_bayar']),
      paymentRejectionReason: _s(r['alasan_tolak_bayar']),
      adminPaymentApproval: () {
        final raw = r['acc_admin'] as String?;
        if (raw != null && raw.isNotEmpty) return PaymentPartyApproval.fromDb(raw);
        if (r['status_bayar'] == 'lunas') return PaymentPartyApproval.approved;
        if (r['status_bayar'] == 'gagal') return PaymentPartyApproval.rejected;
        return PaymentPartyApproval.pending;
      }(),
      umkmPaymentApproval: () {
        final raw = r['acc_umkm'] as String?;
        if (raw != null && raw.isNotEmpty) return PaymentPartyApproval.fromDb(raw);
        if (r['status_bayar'] == 'lunas') return PaymentPartyApproval.approved;
        return PaymentPartyApproval.pending;
      }(),
      adminPaymentRejectionReason: _s(r['alasan_tolak_admin']),
      umkmPaymentRejectionReason: _s(r['alasan_tolak_umkm']),
      creditedToWallet: r['masuk_saldo_at'] != null,
      vendorShareAmount: (r['bagian_vendor'] as num?)?.round(),
      payoutId: _s(r['pencairan_id']),
      paidOutAt: r['dicairkan_at'] == null ? '' : _s(r['dicairkan_at']).split('T').first,
      foodTax: _i(r['pajak_resto']),
      adminTax: _i(r['pajak_ppn']),
      timeline: [
        for (final s in steps.whereType<Map>())
          TimelineStep(
            key: _s(s['key']),
            label: _s(s['label']),
            desc: _s(s['desc']),
            time: _s(s['time'], '-'),
            done: _b(s['done']),
            current: _b(s['current']),
          ),
      ],
      liveTracking: LiveTracking(
        courierName: 'Relawan ${umkm?.name ?? 'Shareasa'}',
        courierPhone: umkm?.phone ?? '-',
        originLabel: umkm?.name ?? '-',
        destinationLabel: target?.name ?? 'Posko Penerima Manfaat',
        currentLocation: _s(r['lokasi_terkini'], '-'),
        eta: _s(r['eta'], '-'),
        progressStep: _i(r['progres_lokasi']).clamp(0, 4),
        lastUpdated: _when(r['updated_at']),
      ),
      proof: hasProof
          ? () {
              final rawUrls = (r['bukti_penyaluran_urls'] as List?)
                      ?.map((e) => '$e'.trim())
                      .where((e) => e.isNotEmpty)
                      .toList() ??
                  const <String>[];
              final primary = _s(
                r['bukti_penyaluran_url'],
                rawUrls.isNotEmpty ? rawUrls.first : 'assets/images/food/proof_handover.svg',
              );
              final seen = <String>{};
              final proofUrls = <String>[
                for (final u in [primary, ...rawUrls])
                  if (u.isNotEmpty && seen.add(u)) u,
              ];
              return DonationProof(
                photo: primary,
                photos: proofUrls,
                receivedBy: _s(r['diterima_oleh']),
                deliveredAt: _when(r['waktu_serah']),
                location: _s(r['lokasi_serah']),
                note: _s(r['catatan_serah']),
                verifiedCode: _s(r['kode_verifikasi']),
                rating: _i(r['rating']),
                review: _s(r['ulasan']),
              );
            }()
          : null,
    );
  }

  // ------------------------------------------------------------ permintaan
  static FoodRequest request(
    Map<String, dynamic> r, {
    Map<String, Umkm> umkms = const {},
    Map<String, dynamic>? counterparts,
  }) {
    final umkm = umkms[_s(r['umkm_id'])];
    final cp = counterparts ?? const <String, dynamic>{};
    return FoodRequest(
      id: _s(r['kode'], _s(r['id'])),
      foodId: _s(r['product_id']),
      foodName: _s(r['nama_makanan']),
      umkmId: _s(r['umkm_id']),
      umkmName: umkm?.name ?? _s(cp['umkm_name'], '-'),
      umkmAddress: umkm?.address ?? '-',
      beneficiaryName: _s(cp['beneficiary_name'], _s(r['nama_penerima'], 'Penerima')),
      beneficiaryPhone: _s(r['hp_penerima'], '-'),
      portions: _i(r['porsi']),
      pickupSlot: _s(r['slot_ambil']),
      pickupCode: _s(r['kode_ambil']),
      status: requestStatusFromDb(_s(r['status'])),
      createdAt: _when(r['created_at']),
      note: _s(r['catatan']),
      rejectionReason: _s(r['alasan_tolak']),
      orderCode: cp['order_code'] as String?,
      donorName: _s(cp['donor_name']),
      donorAvatarUrl: _s(cp['donor_avatar']),
      umkmAvatarUrl: _s(cp['umkm_avatar']),
      beneficiaryAvatarUrl: _s(cp['beneficiary_avatar']),
    );
  }

  // ------------------------------------------------------------ notifikasi
  static AppNotification notification(Map<String, dynamic> r, AppRole role) {
    final t = DateTime.tryParse(_s(r['created_at']));
    return AppNotification(
      id: _s(r['id']),
      role: role,
      title: _s(r['judul']),
      preview: _s(r['ringkasan']),
      body: _s(r['isi']),
      time: t == null ? '-' : formatRelative(t.toLocal()),
      category: _s(r['kategori'], 'Info'),
      read: _b(r['dibaca']),
      targetRoute: r['rute_tujuan'] as String?,
    );
  }

  // ------------------------------------------------------------ chat
  static ChatMessage chatMessage(
    Map<String, dynamic> r, {
    required String donorName,
    required String umkmName,
    String beneficiaryName = 'Penerima Manfaat',
  }) {
    final senderRole = AppRole.fromDb(_s(r['peran_pengirim']));
    final t = DateTime.tryParse(_s(r['created_at']));
    final senderName = switch (senderRole) {
      AppRole.umkm => umkmName,
      AppRole.beneficiary => beneficiaryName,
      AppRole.donor => donorName,
      AppRole.admin => 'Admin Shareasa',
    };
    return ChatMessage(
      id: _s(r['id']),
      senderRole: senderRole,
      senderName: senderName,
      text: _s(r['isi']),
      time: t == null ? '-' : formatTime(t.toLocal()),
      read: _b(r['dibaca']),
      createdAt: t?.toLocal(),
      senderId: r['pengirim_id'] as String?,
      chatId: r['chat_id'] as String?,
    );
  }

  static ChatThread chatThread(
    Map<String, dynamic> r, {
    required List<ChatMessage> messages,
    required AppRole viewerRole,
  }) {
    final channel = ChatChannelType.fromDb(_s(r['channel_type']));
    final r1 = AppRole.fromDb(_s(r['participant_one_role']));
    final r2 = AppRole.fromDb(_s(r['participant_two_role']));
    final n1 = _s(r['participant_one_name']);
    final n2 = _s(r['participant_two_name']);
    final a1 = _s(r['participant_one_avatar']);
    final a2 = _s(r['participant_two_avatar']);

    String nameFor(AppRole target, String fallback) {
      if (r1 == target && n1.isNotEmpty) return n1;
      if (r2 == target && n2.isNotEmpty) return n2;
      return fallback;
    }

    String? avatarFor(AppRole target) {
      if (r1 == target && a1.isNotEmpty) return a1;
      if (r2 == target && a2.isNotEmpty) return a2;
      if (target == AppRole.umkm) {
        final uFoto = _s(r['umkm_foto_url']);
        if (uFoto.isNotEmpty) return uFoto;
      }
      return null;
    }

    final unread = _i(r['unread_count']);
    final sorted = [...messages]..sort((a, b) {
        final ta = a.createdAt;
        final tb = b.createdAt;
        if (ta == null && tb == null) return 0;
        if (ta == null) return -1;
        if (tb == null) return 1;
        return ta.compareTo(tb);
      });
    final lastAt = DateTime.tryParse(_s(r['last_message_at'], _s(r['updated_at'])))?.toLocal();

    return ChatThread(
      id: _s(r['id']),
      remoteChatId: _s(r['id']),
      txId: _s(r['tx_code']),
      txType: _s(r['tx_type'], 'food'),
      channelType: channel,
      umkmId: _s(r['umkm_id']),
      umkmName: nameFor(AppRole.umkm, _s(r['umkm_name'], '-')),
      donorName: nameFor(AppRole.donor, 'Donatur'),
      beneficiaryName: nameFor(AppRole.beneficiary, ''),
      donorAvatarUrl: avatarFor(AppRole.donor),
      umkmAvatarUrl: avatarFor(AppRole.umkm),
      beneficiaryAvatarUrl: avatarFor(AppRole.beneficiary),
      foodName: _s(r['food_name']),
      txStatus: _s(r['tx_status']),
      unreadForDonor: viewerRole == AppRole.donor ? unread : 0,
      unreadForUmkm: viewerRole == AppRole.umkm ? unread : 0,
      unreadForBeneficiary: viewerRole == AppRole.beneficiary ? unread : 0,
      lastMessageAt: lastAt,
      messages: sorted,
      participantOneId: r['participant_one_id'] as String?,
      participantTwoId: r['participant_two_id'] as String?,
      participantOneName: n1.isEmpty ? null : n1,
      participantTwoName: n2.isEmpty ? null : n2,
      participantOneRole: r1,
      participantTwoRole: r2,
      participantOneAvatar: a1.isEmpty ? null : a1,
      participantTwoAvatar: a2.isEmpty ? null : a2,
    );
  }

  static ChatContact chatContact(Map<String, dynamic> r) => ChatContact(
        id: _s(r['id']),
        name: _s(r['name'], 'Pengguna Shareasa'),
        role: AppRole.fromDb(_s(r['role'])),
        city: _s(r['city']),
        avatarUrl: _s(r['avatar_url']).isEmpty ? null : _s(r['avatar_url']),
        umkmId: _s(r['umkm_id']).isEmpty ? null : _s(r['umkm_id']),
        umkmName: _s(r['umkm_name']).isEmpty ? null : _s(r['umkm_name']),
        isOnline: r['is_online'] == true,
        lastActiveAt: DateTime.tryParse(_s(r['last_active_at']))?.toLocal(),
      );

  // ------------------------------------------------------------ voucher, ulasan, retur, komunitas, admin
  static Voucher voucher(Map<String, dynamic> r) => Voucher(
        id: _s(r['id']),
        code: _s(r['kode']).toUpperCase(),
        title: _s(r['judul']),
        description: _s(r['deskripsi']),
        discountType: _s(r['tipe_diskon'], 'fixed'),
        value: _i(r['nilai']),
        maxDiscount: _i(r['maks_diskon']),
        minOrder: _i(r['min_belanja']),
        quota: _i(r['kuota']),
        usedCount: _i(r['terpakai']),
        active: r['aktif'] != false,
        expiresAt: _when(r['berlaku_hingga']),
      );

  static Map<String, dynamic> voucherToDb(Voucher v) => {
        'id': v.id,
        'kode': v.code.trim().toUpperCase(),
        'judul': v.title.trim(),
        'deskripsi': v.description.trim(),
        'tipe_diskon': v.discountType,
        'nilai': v.value,
        'maks_diskon': v.maxDiscount,
        'min_belanja': v.minOrder,
        'kuota': v.quota,
        'aktif': v.active,
      };

  static ProductReview review(Map<String, dynamic> r) => ProductReview(
        id: _s(r['id']),
        productId: _s(r['product_id']),
        umkmId: _s(r['umkm_id']),
        userId: _s(r['user_id']),
        authorName: _s(r['nama_pengulas'], 'Pengguna Shareasa'),
        rating: _i(r['rating']).clamp(1, 5),
        comment: _s(r['komentar']),
        photoUrl: _s(r['foto_url']),
        verified: r['terverifikasi'] != false,
        createdAt: _when(r['created_at']),
      );

  static ReturnRequest returnRequest(Map<String, dynamic> r) => ReturnRequest(
        id: _s(r['id']),
        code: _s(r['kode'], _s(r['id'])),
        orderCode: _s(r['order_kode']),
        userId: _s(r['user_id']),
        requesterName: _s(r['nama_pemohon'], 'Pengguna'),
        reason: _s(r['alasan']),
        detail: _s(r['detail']),
        requestedSolution: _s(r['solusi_diminta'], 'Penggantian Paket'),
        status: _s(r['status'], 'diajukan'),
        adminNote: _s(r['catatan_admin']),
        createdAt: _when(r['created_at']),
      );

  /// Baris `penilaian_transaksi` → rating dua arah.
  static TransactionRating rating(Map<String, dynamic> r) => TransactionRating(
        id: _s(r['id']),
        txId: _s(r['kode_transaksi']),
        fromRole: AppRole.fromDb(_s(r['peran_pemberi'])),
        fromName: _s(r['nama_pemberi'], 'Pengguna'),
        toRole: AppRole.fromDb(_s(r['peran_dinilai'])),
        toName: _s(r['nama_dinilai'], 'Pengguna'),
        toId: _s(r['umkm_id']),
        stars: _i(r['bintang']).clamp(1, 5),
        review: _s(r['ulasan']),
        tags: _strList(r['tag']),
        createdAt: _when(r['updated_at'] ?? r['created_at']),
      );

  /// Baris `laporan_pengguna` → laporan.
  static UserReport report(Map<String, dynamic> r) => UserReport(
        id: _s(r['kode'], _s(r['id'])),
        remoteId: _s(r['id']),
        txId: _s(r['kode_transaksi']),
        reporterRole: AppRole.fromDb(_s(r['peran_pelapor'])),
        reporterName: _s(r['nama_pelapor'], 'Pengguna'),
        reportedRole: AppRole.fromDb(_s(r['peran_terlapor'])),
        reportedName: _s(r['nama_terlapor'], 'Pengguna'),
        reportedId: _s(r['umkm_id']),
        category: _s(r['kategori']),
        description: _s(r['deskripsi']),
        status: ReportStatus.fromDb(_s(r['status'])),
        adminNote: _s(r['catatan_admin']),
        createdAt: _when(r['created_at']),
      );

  static CommunityPost communityPost(Map<String, dynamic> r) => CommunityPost(
        id: _s(r['id']),
        userId: _s(r['user_id']),
        authorName: _s(r['nama_penulis'], 'Pengguna Shareasa'),
        authorRole: AppRole.fromDb(_s(r['peran_penulis'])),
        title: _s(r['judul']),
        body: _s(r['isi']),
        tag: _s(r['tag'], 'Cerita Berbagi'),
        photoUrl: _s(r['foto_url']),
        likesCount: _i(r['likes_count']),
        createdAt: _when(r['created_at']),
      );

  static AdminUserSummary adminUser(Map<String, dynamic> r) => AdminUserSummary(
        id: _s(r['id']),
        name: _s(r['nama_lengkap'], 'Tanpa Nama'),
        email: _s(r['email'], '-'),
        phone: _s(r['no_hp'], '-'),
        role: AppRole.fromDb(_s(r['role'])),
        city: _s(r['kota']),
        points: _i(r['poin']),
        verified: _b(r['terverifikasi']),
        createdAt: _when(r['created_at']),
      );

  static AdminAnalyticsSummary adminAnalytics(Map<String, dynamic> r) {
    Map<String, int> intMap(Object? raw) {
      if (raw is! Map) return const {};
      return {for (final e in raw.entries) '${e.key}': _i(e.value)};
    }

    return AdminAnalyticsSummary(
      trafficViews: _i(r['traffic_views']),
      uniqueSessions: _i(r['unique_sessions']),
      productViews: _i(r['product_views']),
      addToCartCount: _i(r['add_to_cart']),
      checkoutStarts: _i(r['checkout_starts']),
      completedOrders: _i(r['completed_orders']),
      conversionRate: _d(r['conversion_rate']),
      aov: _i(r['aov']),
      totalGmv: _i(r['total_gmv']),
      totalPortions: _i(r['total_portions']),
      totalUsers: _i(r['total_users']),
      totalUmkm: _i(r['total_umkm']),
      totalProducts: _i(r['total_products']),
      lowStockProducts: _i(r['low_stock_products']),
      pendingReturns: _i(r['pending_returns']),
      pendingPayments: _i(r['pending_payments']),
      ordersByStatus: intMap(r['orders_by_status']),
      ordersByPayment: intMap(r['orders_by_payment']),
    );
  }

  static UmkmAnalyticsSummary umkmAnalytics(Map<String, dynamic> r) {
    Map<String, int> intMap(Object? raw) {
      if (raw is! Map) return const {};
      return {for (final e in raw.entries) '${e.key}': _i(e.value)};
    }

    final rawTop = (r['top_products'] as List?) ?? const [];
    final rawDaily = (r['daily_trend'] as List?) ?? const [];

    return UmkmAnalyticsSummary(
      totalOrders: _i(r['total_orders']),
      paidOrders: _i(r['paid_orders']),
      completedOrders: _i(r['completed_orders']),
      pendingAccUmkm: _i(r['pending_acc_umkm']),
      totalGmv: _i(r['total_gmv']),
      netRevenue: _i(r['net_revenue']),
      walletBalance: _i(r['wallet_balance']),
      totalWithdrawn: _i(r['total_withdrawn']),
      totalPortions: _i(r['total_portions']),
      aov: _i(r['aov']),
      productViews: _i(r['product_views']),
      addToCartCount: _i(r['add_to_cart']),
      conversionRate: _d(r['conversion_rate']),
      totalProducts: _i(r['total_products']),
      lowStockProducts: _i(r['low_stock_products']),
      averageRating: _d(r['average_rating']),
      reviewCount: _i(r['review_count']),
      topProducts: [
        for (final item in rawTop.whereType<Map>())
          TopProductStat(
            name: _s(item['name'], '-'),
            portions: _i(item['portions']),
            revenue: _i(item['revenue']),
            orders: _i(item['orders']),
          ),
      ],
      dailyTrend: [
        for (final item in rawDaily.whereType<Map>())
          DailySalesPoint(
            date: _s(item['date']),
            label: _s(item['label']),
            revenue: _i(item['revenue']),
            portions: _i(item['portions']),
            orders: _i(item['orders']),
          ),
      ],
      ordersByStatus: intMap(r['orders_by_status']),
      ordersByCourier: intMap(r['orders_by_courier']),
    );
  }

  // ------------------------------------------------------------ pencairan dana vendor
  static PayoutSettings payoutSettings(Map<String, dynamic> r) {
    final jam = _s(r['jam_cair'], '23:59').split(':');
    return PayoutSettings(
      commissionPercent: _d(r['komisi_persen']),
      fidyahCommissionPercent: _d(r['komisi_fidyah_persen']),
      // Kolom pajak belum ada di server → server belum memungut pajak, jadi aplikasi juga 0%.
      restaurantTaxPercent: r.containsKey('pajak_resto_persen') ? _d(r['pajak_resto_persen']) : 0,
      adminVatPercent: r.containsKey('ppn_admin_persen') ? _d(r['ppn_admin_persen']) : 0,
      payoutHour: (int.tryParse(jam.first) ?? 23).clamp(0, 23),
      payoutMinute: (int.tryParse(jam.length > 1 ? jam[1] : '59') ?? 59).clamp(0, 59),
      requireCompleted: _s(r['syarat_cair'], 'selesai') != 'lunas',
      minPayout: _i(r['minimum_cair']),
      gosendShippingToVendor: _b(r['ongkir_gosend_ke_vendor']),
      vendorShippingToVendor: r['ongkir_vendor_ke_vendor'] != false,
      enabled: r['aktif'] != false,
      testMode: r['mode_uji'] == true,
    );
  }

  static Map<String, dynamic> payoutSettingsToDb(PayoutSettings s) => {
        'p_komisi_persen': s.commissionPercent,
        'p_komisi_fidyah_persen': s.fidyahCommissionPercent,
        'p_pajak_resto_persen': s.restaurantTaxPercent,
        'p_ppn_admin_persen': s.adminVatPercent,
        'p_jam_cair': s.timeLabel,
        'p_syarat_cair': s.requireCompleted ? 'selesai' : 'lunas',
        'p_minimum_cair': s.minPayout,
        'p_ongkir_gosend_ke_vendor': s.gosendShippingToVendor,
        'p_ongkir_vendor_ke_vendor': s.vendorShippingToVendor,
        'p_aktif': s.enabled,
      };

  static PayoutBatch payoutBatch(Map<String, dynamic> r, {Map<String, Umkm> umkms = const {}}) {
    final umkmId = _s(r['umkm_id']);
    final codes = r['kode_pesanan'];
    final transferredAt = DateTime.tryParse(_s(r['ditransfer_at']));
    return PayoutBatch(
      id: _s(r['id']),
      umkmId: umkmId,
      umkmName: umkms[umkmId]?.name ?? 'UMKM',
      date: _s(r['tanggal']),
      amount: _i(r['jumlah']),
      orderIds: codes is List ? [for (final c in codes) '$c'] : const [],
      commissionTotal: _i(r['total_komisi']),
      platformTotal: _i(r['total_platform']),
      adminTaxTotal: _i(r['total_pajak_ppn']),
      foodTaxTotal: _i(r['total_pajak_resto']),
      status: PayoutBatchStatus.fromDb(_s(r['status'])),
      transferredAt: transferredAt == null ? '' : formatDateTime(transferredAt.toLocal()),
      note: _s(r['catatan']),
      bankName: _s(r['nama_bank']),
      accountNumber: _s(r['nomor_rekening']),
      accountHolder: _s(r['atas_nama']),
      balanceAlreadyDeducted: _b(r['saldo_sudah_dipotong']),
    );
  }

  static VendorBankAccount bankAccount(Map<String, dynamic> r) => VendorBankAccount(
        bankName: _s(r['nama_bank']),
        accountNumber: _s(r['nomor_rekening']),
        accountHolder: _s(r['atas_nama']),
      );
}
