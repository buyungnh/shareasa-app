import '../../core/utils/formatters.dart';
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

  static String _defaultFoodImage(String category) => switch (category) {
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
      image: _s(r['foto_url']).isEmpty ? _defaultFoodImage(category) : _s(r['foto_url']),
    );
  }

  // ------------------------------------------------------------ produk
  static FoodProduct product(Map<String, dynamic> r) {
    final category = _s(r['kategori'], 'Nasi Box');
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
      image: _s(r['foto_url']).isEmpty ? _defaultFoodImage(category) : _s(r['foto_url']),
    );
  }

  /// Kolom yang boleh ditulis UMKM pemilik (RLS `products`).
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
          ? DonationProof(
              photo: _s(r['bukti_penyaluran_url'], 'assets/images/food/proof_handover.svg'),
              receivedBy: _s(r['diterima_oleh']),
              deliveredAt: _when(r['waktu_serah']),
              location: _s(r['lokasi_serah']),
              note: _s(r['catatan_serah']),
              verifiedCode: _s(r['kode_verifikasi']),
              rating: _i(r['rating']),
              review: _s(r['ulasan']),
            )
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
    );
  }
}
