import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/formatters.dart';
import '../../core/utils/geo.dart' as geo;
import '../data/mock_seed.dart';
import '../data/supabase_repository.dart';
import '../data/surabaya_directory.dart';
import '../data/sync_service.dart';
import '../models/models.dart';

/// Snapshot seluruh data aplikasi (setara `state` di `js/state.js`).
class AppData {
  const AppData({
    required this.profiles,
    required this.umkms,
    required this.products,
    required this.donations,
    required this.requests,
    required this.chats,
    required this.notifications,
    required this.faqs,
    this.donationDraft = const DonationDraft(),
    this.fidyahDraft = const FidyahDraft(),
    this.requestDraft = const RequestDraft(),
    this.beneficiaryFilters = const BeneficiaryFilters(),
    this.donorFilters = const DonorFilters(),
    this.settings = const AppSettings(),
    this.userLocation,
  });

  factory AppData.seed() => AppData(
    profiles: MockSeed.profiles,
    umkms: MockSeed.umkms,
    products: MockSeed.products,
    donations: MockSeed.donations,
    requests: MockSeed.requests,
    chats: MockSeed.chats,
    notifications: MockSeed.notifications,
    faqs: MockSeed.faqs,
    donationDraft: DonationDraft(customPickupAddress: MockSeed.donorProfile.address),
    fidyahDraft: FidyahDraft(
      donorName: MockSeed.donorProfile.name,
      donorPhone: MockSeed.donorProfile.phone,
      niat: "Saya niat menunaikan fidyah untuk mengganti puasa Ramadhan karena Allah Ta'ala.",
    ),
  );

  final Map<AppRole, UserProfile> profiles;
  final List<Umkm> umkms;
  final List<FoodProduct> products;
  final List<Donation> donations;
  final List<FoodRequest> requests;
  final List<ChatThread> chats;
  final List<AppNotification> notifications;
  final List<Faq> faqs;
  final DonationDraft donationDraft;
  final FidyahDraft fidyahDraft;
  final RequestDraft requestDraft;
  final BeneficiaryFilters beneficiaryFilters;
  final DonorFilters donorFilters;
  final AppSettings settings;

  /// Lokasi GPS pengguna (setelah diizinkan). Dipakai menghitung `Umkm.distanceKm`.
  final ({double lat, double lng})? userLocation;

  UserProfile profileOf(AppRole role) => profiles[role]!;

  /// ID UMKM milik akun UMKM yang sedang login.
  String get myUmkmId => profiles[AppRole.umkm]?.umkmId ?? 'umkm-01';

  /// Kunci kota dari teks lokasi: "Wonokromo, Surabaya" → "surabaya",
  /// "Surabaya Timur" → "surabaya", "Kota Bandung" → "bandung". Kosong bila tidak diisi.
  static String cityKey(String location) {
    var c = location.split(',').last.trim().toLowerCase();
    c = c.replaceFirst(RegExp(r'^(kota|kab\.?|kabupaten)\s+'), '');
    c = c.replaceFirst(RegExp(r'\s+(pusat|utara|timur|selatan|barat)$'), '');
    return c;
  }

  /// UMKM di kota yang sama dengan [location] (mis. kota profil pengguna).
  /// Lokasi kosong → semua UMKM (tanpa filter).
  List<Umkm> umkmsIn(String location) {
    final key = cityKey(location);
    if (key.isEmpty) return umkms;
    return umkms
        .where((u) => cityKey(u.area) == key || u.address.toLowerCase().contains(key))
        .toList();
  }

  /// Produk milik UMKM di kota yang sama dengan [location].
  List<FoodProduct> productsIn(String location) {
    final ids = {for (final u in umkmsIn(location)) u.id};
    return products.where((p) => ids.contains(p.umkmId)).toList();
  }

  /// Nama kota untuk ditampilkan: "wonokromo, surabaya" → "Surabaya".
  static String cityLabel(String location) {
    final key = cityKey(location);
    return key.isEmpty ? '' : key.split(' ').map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1)).join(' ');
  }

  /// Salinan dengan lokasi GPS pengguna dan jarak ke tiap UMKM (seperti ShopeeFood).
  AppData withUserLocation(double lat, double lng) {
    final loc = (lat: lat, lng: lng);
    return copyWith(userLocation: loc, umkms: umkmsWithDistance(umkms, loc));
  }

  /// Jarak dari [me] ke tiap UMKM yang sudah punya koordinat toko; selain itu kosong.
  static List<Umkm> umkmsWithDistance(List<Umkm> list, ({double lat, double lng})? me) => [
        for (final u in list)
          if (me != null && u.hasLocation)
            u.copyWith(distanceKm: geo.distanceKm(me.lat, me.lng, u.lat!, u.lng!))
          else
            u.copyWith(clearDistance: true),
      ];

  Umkm? umkmById(String? id) => _firstWhere(umkms, (u) => u.id == id);
  FoodProduct? foodById(String? id) => _firstWhere(products, (p) => p.id == id);
  Donation? donationById(String? id) => _firstWhere(donations, (d) => d.id == id);
  FoodRequest? requestById(String? id) => _firstWhere(requests, (r) => r.id == id);
  ChatThread? chatByTx(String? txId) => _firstWhere(chats, (c) => c.txId == txId);
  AppNotification? notificationById(String? id) => _firstWhere(notifications, (n) => n.id == id);

  List<FoodProduct> productsOfUmkm(String umkmId) => products.where((p) => p.umkmId == umkmId).toList();

  int unreadNotifications(AppRole role) => notifications.where((n) => n.role == role && !n.read).length;

  int unreadChats(AppRole role) {
    if (role == AppRole.beneficiary) return 0;
    return chats.fold(0, (sum, c) => sum + c.unreadFor(role));
  }

  int pendingRequestsFor(String umkmId) =>
      requests.where((r) => r.umkmId == umkmId && r.status == RequestStatus.submitted).length;

  AppData copyWith({
    Map<AppRole, UserProfile>? profiles,
    List<Umkm>? umkms,
    List<FoodProduct>? products,
    List<Donation>? donations,
    List<FoodRequest>? requests,
    List<ChatThread>? chats,
    List<AppNotification>? notifications,
    DonationDraft? donationDraft,
    FidyahDraft? fidyahDraft,
    RequestDraft? requestDraft,
    BeneficiaryFilters? beneficiaryFilters,
    DonorFilters? donorFilters,
    AppSettings? settings,
    ({double lat, double lng})? userLocation,
  }) {
    return AppData(
      profiles: profiles ?? this.profiles,
      umkms: umkms ?? this.umkms,
      products: products ?? this.products,
      donations: donations ?? this.donations,
      requests: requests ?? this.requests,
      chats: chats ?? this.chats,
      notifications: notifications ?? this.notifications,
      faqs: faqs,
      donationDraft: donationDraft ?? this.donationDraft,
      fidyahDraft: fidyahDraft ?? this.fidyahDraft,
      requestDraft: requestDraft ?? this.requestDraft,
      beneficiaryFilters: beneficiaryFilters ?? this.beneficiaryFilters,
      donorFilters: donorFilters ?? this.donorFilters,
      settings: settings ?? this.settings,
      userLocation: userLocation ?? this.userLocation,
    );
  }

  static T? _firstWhere<T>(List<T> list, bool Function(T) test) {
    for (final item in list) {
      if (test(item)) return item;
    }
    return null;
  }
}

final appStoreProvider = NotifierProvider<AppStore, AppData>(AppStore.new);

/// Semua mutasi data ada di sini (setara `State.update` di prototipe).
///
/// Perubahan selalu diterapkan ke memori lebih dulu (UI langsung berubah).
/// Untuk akun asli dengan `USE_MOCK_DATA=false`, [SyncService] lalu
/// meneruskannya ke Supabase (RPC/tabel) dan memuat ulang data server.
class AppStore extends Notifier<AppData> {
  final _rand = Random();

  @override
  AppData build() => AppData.seed();

  void resetDemo() {
    final loc = state.userLocation;
    final seed = AppData.seed();
    state = loc == null ? seed : seed.withUserLocation(loc.lat, loc.lng);
  }

  SyncService get _syncer => ref.read(syncServiceProvider);

  void _sync(String label, Future<void> Function(SupabaseRepository repo) op, {bool refresh = true}) =>
      _syncer.push(label, op, refreshAfter: refresh);

  /// Gabungkan katalog UMKM & menu publik dari Supabase ke state saat ini
  /// (dipakai agar daftar 13+ UMKM nyata Surabaya Timur & menunya langsung tampil
  /// dari Supabase bahkan sebelum login penuh / saat mode demo).
  void mergeRemoteCatalog(List<Umkm> remoteUmkms, List<FoodProduct> remoteProducts) {
    if (remoteUmkms.isEmpty) return;
    final remoteIds = {for (final u in remoteUmkms) u.id};
    final remoteProductIds = {for (final p in remoteProducts) p.id};
    final mergedUmkms = [
      ...remoteUmkms,
      for (final u in state.umkms)
        if (!remoteIds.contains(u.id)) u,
    ];
    final mergedProducts = [
      ...remoteProducts,
      for (final p in state.products)
        if (!remoteProductIds.contains(p.id)) p,
    ];
    state = state.copyWith(
      umkms: _withDistances(mergedUmkms),
      products: mergedProducts,
    );
  }

  /// Ganti data dengan hasil muat dari Supabase (draf & pengaturan dipertahankan).
  void applyRemote(RemoteSnapshot s, AppRole role) {
    var profiles = state.profiles;
    if (role == AppRole.umkm && s.myUmkmId != null) {
      // Data toko diambil dari baris `umkm` milik akun ini, bukan dari data contoh.
      final store = s.umkms.where((u) => u.id == s.myUmkmId).firstOrNull;
      final old = profiles[AppRole.umkm]!;
      profiles = {
        ...profiles,
        AppRole.umkm: store == null
            ? old.copyWith(umkmId: s.myUmkmId)
            : old.copyWith(
                umkmId: s.myUmkmId,
                storeName: store.name,
                openHours: store.openHours,
                halalCertified: store.halal,
                category: store.category,
                verified: store.verified,
                address: store.address.isEmpty ? old.address : store.address,
                city: store.area.isEmpty ? old.city : store.area,
                storeLat: store.lat,
                storeLng: store.lng,
              ),
      };
    }
    final firstFood = s.products.where((p) => p.isAvailable).firstOrNull;
    state = state.copyWith(
      profiles: profiles,
      umkms: _withDistances(s.umkms),
      products: s.products,
      donations: s.donations,
      requests: s.requests,
      chats: s.chats,
      notifications: s.notifications,
      donationDraft: s.products.any((p) => p.id == state.donationDraft.foodId) || firstFood == null
          ? null
          : state.donationDraft.copyWith(foodId: firstFood.id),
      fidyahDraft: s.umkms.any((u) => u.id == state.fidyahDraft.umkmId) || s.umkms.isEmpty
          ? null
          : state.fidyahDraft.copyWith(umkmId: s.umkms.first.id),
    );
  }

  String _randId(String prefix, int min, int span) => '$prefix${min + _rand.nextInt(span)}';

  /// Kode transaksi `PREFIX-YYYY-NNNNNN` (dibuat di aplikasi, divalidasi database).
  String _txCode(String prefix) => '$prefix-${DateTime.now().year}-${(100000 + _rand.nextInt(900000))}';

  AppNotification _notif({
    required AppRole role,
    required String title,
    required String preview,
    required String body,
    required String category,
    String? target,
  }) => AppNotification(
    id: 'notif-${DateTime.now().microsecondsSinceEpoch}',
    role: role,
    title: title,
    preview: preview,
    body: body,
    time: 'Baru saja',
    category: category,
    targetRoute: target,
  );

  // ---------------------------------------------------------------- Profil
  /// [sync] `false` dipakai saat profil berasal dari server (tidak perlu ditulis balik).
  void updateProfile(AppRole role, UserProfile Function(UserProfile p) change, {bool sync = true}) {
    final updated = change(state.profileOf(role));
    if (sync) _sync('Profil', (r) => r.updateProfile(updated), refresh: false);
    var umkms = state.umkms;
    if (role == AppRole.umkm && updated.umkmId != null) {
      umkms = [
        for (final u in umkms)
          if (u.id == updated.umkmId)
            u.copyWith(
              name: updated.storeName,
              owner: updated.name,
              category: updated.category,
              address: updated.address,
              area: updated.city,
              openHours: updated.openHours,
              phone: updated.phone,
              halal: updated.halalCertified,
              description: updated.bio,
              lat: updated.storeLat,
              lng: updated.storeLng,
            )
          else
            u,
      ];
      umkms = _withDistances(umkms);
    }
    state = state.copyWith(profiles: {...state.profiles, role: updated}, umkms: umkms);
  }

  /// Simpan lokasi GPS pengguna lalu hitung ulang jarak ke semua UMKM (seperti ShopeeFood).
  void setUserLocation(double lat, double lng) => state = state.withUserLocation(lat, lng);

  List<Umkm> _withDistances(List<Umkm> list) => AppData.umkmsWithDistance(list, state.userLocation);

  void toggleHideBalance() => updateProfile(AppRole.donor, (p) => p.copyWith(hideBalance: !p.hideBalance));

  void setDonorCity(String city) => updateProfile(AppRole.donor, (p) => p.copyWith(city: city));

  void updateSettings(AppSettings Function(AppSettings s) change) =>
      state = state.copyWith(settings: change(state.settings));

  // ---------------------------------------------------------------- Draf & filter
  void updateDonationDraft(DonationDraft Function(DonationDraft d) change) =>
      state = state.copyWith(donationDraft: change(state.donationDraft));

  void updateFidyahDraft(FidyahDraft Function(FidyahDraft d) change) =>
      state = state.copyWith(fidyahDraft: change(state.fidyahDraft));

  void updateRequestDraft(RequestDraft Function(RequestDraft d) change) =>
      state = state.copyWith(requestDraft: change(state.requestDraft));

  void updateDonorFilters(DonorFilters Function(DonorFilters f) change) =>
      state = state.copyWith(donorFilters: change(state.donorFilters));

  void updateBeneficiaryFilters(BeneficiaryFilters Function(BeneficiaryFilters f) change) =>
      state = state.copyWith(beneficiaryFilters: change(state.beneficiaryFilters));

  void addRecentSearch(String term) {
    final q = term.trim();
    if (q.isEmpty) return;
    final f = state.beneficiaryFilters;
    if (f.recentSearches.contains(q)) return;
    updateBeneficiaryFilters((f) => f.copyWith(recentSearches: [q, ...f.recentSearches]));
  }

  // ---------------------------------------------------------------- Donasi (DON-07)
  /// Membuat donasi dari draf. Pembayaran **disimulasikan** (`isSimulated = true`).
  Donation confirmDonation() {
    final d = state.donationDraft;
    final isDirect = d.mode == DonationMode.directFood;
    final food = isDirect ? null : state.foodById(d.foodId);
    final umkm = food == null ? null : state.umkmById(food.umkmId);
    final donor = state.profileOf(AppRole.donor);
    final id = _txCode('DON');
    final total = isDirect ? 0 : d.portions * (food?.pricePerPortion ?? 0);
    final umkmName = isDirect ? 'Posko Shareasa ${AppData.cityLabel(donor.city)}'.trim() : (umkm?.name ?? '-');
    final foodName = isDirect ? d.customFoodName : (food?.name ?? '-');
    final target = SurabayaDirectory.recipientById(d.targetRecipientId);

    final donation = Donation(
      id: id,
      type: DonationType.food,
      mode: d.mode,
      foodId: food?.id,
      foodName: foodName,
      umkmId: isDirect ? 'umkm-01' : (umkm?.id ?? 'umkm-01'),
      umkmName: umkmName,
      donorName: donor.name,
      portions: d.portions,
      unitPrice: food?.pricePerPortion ?? 0,
      totalAmount: total,
      paymentMethod: isDirect ? 'Donasi Langsung' : d.paymentMethod,
      status: DonationStatus.pending,
      createdAt: 'Baru saja',
      scheduledDate: d.scheduledDate,
      note: d.note,
      customDietary: isDirect ? d.customDietary : '',
      customCookingTime: isDirect ? d.customCookingTime : '',
      customExpiryTime: isDirect ? d.customExpiryTime : '',
      customPickupAddress: isDirect ? d.customPickupAddress : '',
      isSimulated: !isDirect,
      targetRecipientId: target?.id ?? '',
      liveTracking: LiveTracking(
        courierName: 'Kang Rizal (Relawan Shareasa)',
        courierPhone: '0813-7745-2210',
        originLabel: isDirect ? 'Lokasi Donatur' : umkmName,
        destinationLabel: target?.name ?? 'Posko Penyaluran Sekitar',
        currentLocation: '${isDirect ? 'Lokasi Donatur' : umkmName} (Menunggu Konfirmasi)',
        coords: '-6.9568, 107.6382',
        eta: 'Estimasi 40 menit',
        progressStep: 0,
      ),
      timeline: [
        TimelineStep(
          key: 'pending',
          label: 'Donasi Diterima',
          desc: isDirect ? 'Jadwal penjemputan tercatat' : 'Pembayaran ${d.paymentMethod} (simulasi) tercatat',
          time: 'Baru saja',
          done: true,
          current: true,
        ),
        const TimelineStep(key: 'accepted', label: 'Dikonfirmasi UMKM', desc: 'Menunggu konfirmasi mitra'),
        TimelineStep(key: 'preparing', label: 'Sedang Disiapkan', desc: '${d.portions} porsi dimasak & dikemas'),
        const TimelineStep(key: 'ready', label: 'Siap Disalurkan', desc: 'Tersedia untuk penerima manfaat'),
        const TimelineStep(key: 'completed', label: 'Selesai Diterima', desc: 'Seluruh porsi tersalurkan'),
      ],
    );

    final products = [
      for (final p in state.products)
        if (!isDirect && p.id == food?.id)
          p.copyWith(fundedPortions: p.fundedPortions + d.portions, stockAvailable: p.stockAvailable + d.portions)
        else
          p,
    ];

    state = state.copyWith(
      donations: [donation, ...state.donations],
      products: products,
      profiles: {
        ...state.profiles,
        AppRole.donor: donor.copyWith(points: donor.points + d.portions * 10),
      },
      notifications: [
        _notif(
          role: AppRole.donor,
          title: 'Donasi Berhasil Dibuat!',
          preview: '${d.portions} porsi $foodName telah diteruskan ke $umkmName.',
          body:
              'Terima kasih! Donasi $id sebanyak ${d.portions} porsi telah tercatat dan diteruskan ke mitra UMKM untuk segera disiapkan.',
          category: 'Donasi',
          target: '/donor/donation/$id/track',
        ),
        if (!isDirect)
          _notif(
            role: AppRole.umkm,
            title: 'Sponsor Donasi ${d.portions} Porsi Diterima',
            preview: 'Donatur ${donor.name} mensponsori ${d.portions} porsi $foodName.',
            body:
                'Pesanan donasi $id telah tercatat (pembayaran simulasi). Mohon perbarui status distribusi setelah pengemasan selesai.',
            category: 'Distribusi',
            target: '/umkm/distributions/$id/status',
          ),
        ...state.notifications,
      ],
    );
    // Donasi langsung (tanpa UMKM) belum punya alur di server — tetap lokal.
    if (!isDirect) _sync('Donasi', (r) => r.createFoodDonation(donation));
    return donation;
  }

  /// Menyiapkan draf untuk "Donasi Lagi" / tombol donasi di detail makanan.
  void startSponsorDraft(String foodId, {int portions = 5}) =>
      updateDonationDraft((d) => d.copyWith(mode: DonationMode.umkmSponsor, foodId: foodId, portions: portions));

  // ---------------------------------------------------------------- Fidyah (DON-15)
  Donation confirmFidyah() {
    final f = state.fidyahDraft;
    final umkm = state.umkmById(f.umkmId) ?? state.umkms.first;
    final total = fidyahTotal(f);
    final portions = fidyahPortions(total);
    final id = _txCode('FID');
    final target = SurabayaDirectory.recipientById(f.targetRecipientId);

    final donation = Donation(
      id: id,
      type: DonationType.fidyah,
      foodName: 'Penyaluran Fidyah (${f.days} Hari)',
      umkmId: umkm.id,
      umkmName: umkm.name,
      donorName: f.donorName,
      fidyahDays: f.days,
      fidyahPeople: f.people,
      ratePerDay: f.ratePerDay,
      portions: portions,
      totalAmount: total,
      paymentMethod: f.paymentMethod,
      niat: f.niat,
      status: DonationStatus.accepted,
      createdAt: 'Baru saja',
      scheduledDate: 'Penyaluran dalam 24 jam',
      note: 'Konversi Fidyah ±$portions porsi makanan bergizi.',
      isSimulated: true,
      targetRecipientId: target?.id ?? '',
      liveTracking: LiveTracking(
        courierName: 'Tim Penyalur ${umkm.name}',
        courierPhone: umkm.phone,
        originLabel: umkm.name,
        destinationLabel: target?.name ?? 'Penerima Manfaat ${umkm.area}',
        currentLocation: '${umkm.name} (Dialokasikan ke Dapur)',
        coords: '-6.9681, 107.6312',
        eta: 'Estimasi 35 menit',
        progressStep: 1,
      ),
      timeline: [
        TimelineStep(
          key: 'pending',
          label: 'Pembayaran Fidyah Diterima',
          desc: '${f.paymentMethod} (simulasi) tercatat',
          time: 'Baru saja',
          done: true,
        ),
        TimelineStep(
          key: 'accepted',
          label: 'Dialokasikan ke Mitra UMKM',
          desc: '${umkm.name} menerima amanah penyaluran',
          time: 'Baru saja',
          done: true,
          current: true,
        ),
        TimelineStep(key: 'preparing', label: 'Paket Makanan Disiapkan', desc: '$portions porsi dimasak segar'),
        const TimelineStep(key: 'completed', label: 'Fidyah Tersalurkan', desc: 'Diserahkan kepada penerima manfaat'),
      ],
    );

    state = state.copyWith(
      donations: [donation, ...state.donations],
      notifications: [
        _notif(
          role: AppRole.donor,
          title: 'Pembayaran Fidyah Tercatat',
          preview: 'Fidyah ${f.days} hari dialokasikan ke ${umkm.name}.',
          body:
              'Fidyah $id sebesar ${formatRupiah(total)} (simulasi) telah dialokasikan ke ${umkm.name} untuk disalurkan menjadi ±$portions porsi makanan.',
          category: 'Fidyah',
          target: '/donor/fidyah/status/$id',
        ),
        ...state.notifications,
      ],
    );
    _sync('Fidyah', (r) => r.createFidyah(donation, f.donorPhone));
    return donation;
  }

  static int fidyahTotal(FidyahDraft f) => f.days * f.people * f.ratePerDay;

  /// Estimasi porsi: `round(total / 20000)`, minimal 1 (aturan prototipe).
  static int fidyahPortions(int total) => max(1, (total / 20000).round());

  // ---------------------------------------------------------------- Status distribusi
  static const _locMap = {
    DonationStatus.pending: (0, 'Menunggu Konfirmasi', 'Estimasi 40 menit'),
    DonationStatus.accepted: (1, 'Sedang Dikemas', 'Estimasi 30 menit'),
    DonationStatus.preparing: (2, 'Relawan Menuju Posko', 'Estimasi 15 menit'),
    DonationStatus.ready: (3, 'Simpang Bojongsoang (400 m dari Titik Salur)', 'Estimasi 5 menit'),
    DonationStatus.completed: (4, 'Tiba di Titik Penyaluran Penerima Manfaat', 'Sudah Tersalurkan'),
  };

  /// UMKM-10: ubah status donasi ke [next].
  void setDonationStatus(String id, DonationStatus next, {bool sync = true}) {
    if (sync) _sync('Status distribusi', (r) => r.updateOrderStatus(id, next));
    _updateDonation(id, (d) {
      final idx = d.timeline.indexWhere((t) => t.key == next.name);
      final timeline = [
        for (var i = 0; i < d.timeline.length; i++)
          d.timeline[i].copyWith(
            done: i <= idx,
            current: i == idx && next != DonationStatus.completed,
            time: i == idx ? 'Baru saja' : null,
          ),
      ];
      final loc = _locMap[next] ?? _locMap[DonationStatus.preparing]!;
      final locLabel = loc.$1 <= 1 ? '${d.umkmName} (${loc.$2})' : loc.$2;
      return d.copyWith(
        status: next,
        timeline: idx == -1 ? d.timeline : timeline,
        liveTracking: d.liveTracking?.copyWith(
          progressStep: loc.$1,
          currentLocation: locLabel,
          eta: loc.$3,
          lastUpdated: 'Baru saja',
        ),
      );
    });
  }

  /// DON-09: tombol simulasi "Langkah Berikutnya" di halaman pelacakan.
  void advanceDonationStep(String id) {
    final d = state.donationById(id);
    if (d == null) return;
    final nextIdx = d.timeline.indexWhere((t) => !t.done);
    if (nextIdx == -1) return;
    final next = DonationStatus.values.firstWhere(
      (s) => s.name == d.timeline[nextIdx].key,
      orElse: () => DonationStatus.preparing,
    );
    // Simulasi sisi donatur (mode demo) — tidak dikirim ke server.
    setDonationStatus(id, next, sync: false);
    if (next == DonationStatus.completed && state.donationById(id)?.proof == null) {
      _updateDonation(
        id,
        (d) => d.copyWith(
          proof: DonationProof(
            photo: d.isFidyah ? 'assets/images/food/proof_fidyah.svg' : 'assets/images/food/proof_handover.svg',
            receivedBy: 'Koordinator Posko Penerima Manfaat',
            deliveredAt: 'Baru saja',
            location: [
              d.liveTracking?.destinationLabel ?? 'Posko Penerima Manfaat',
              AppData.cityLabel(state.profileOf(AppRole.donor).city),
            ].where((s) => s.isNotEmpty).join(', '),
            note:
                'Alhamdulillah ${d.portions} porsi ${d.foodName} telah disalurkan dengan baik dan diterima langsung oleh penerima manfaat.',
            verifiedCode: 'VER-${d.id.substring(d.id.length - 3)}',
          ),
        ),
      );
    }
  }

  /// UMKM-10: selesaikan donasi + unggah bukti penyerahan.
  void completeDonationWithProof(
    String id, {
    required String photo,
    required String receivedBy,
    required String location,
    required String note,
  }) {
    final d = state.donationById(id);
    if (d == null) return;
    _sync(
      'Bukti penyerahan',
      (r) => r.completeOrderWithProof(id, photo: photo, receivedBy: receivedBy, location: location, note: note),
    );
    _updateDonation(
      id,
      (d) => d.copyWith(
        status: DonationStatus.completed,
        timeline: [
          for (final t in d.timeline) t.copyWith(done: true, current: false, time: t.time == '-' ? 'Baru saja' : null),
        ],
        liveTracking: d.liveTracking?.copyWith(
          progressStep: 4,
          currentLocation: 'Tiba di $location',
          eta: 'Sudah Tersalurkan',
          lastUpdated: 'Baru saja',
        ),
        proof: DonationProof(
          photo: photo,
          receivedBy: receivedBy,
          deliveredAt: 'Baru saja',
          location: location,
          note: note,
          verifiedCode: 'VER-${d.id.substring(d.id.length - 3)}',
          rating: d.proof?.rating ?? 0,
          review: d.proof?.review ?? '',
        ),
      ),
    );
    state = state.copyWith(
      chats: [
        for (final c in state.chats)
          if (c.txId == d.id)
            c.copyWith(
              unreadForDonor: c.unreadForDonor + 1,
              messages: [
                ...c.messages,
                ChatMessage(
                  id: 'msg-proof-${DateTime.now().microsecondsSinceEpoch}',
                  senderRole: AppRole.umkm,
                  senderName: d.umkmName,
                  text:
                      'Foto bukti penyerahan untuk ${d.id} telah kami unggah! Paket diterima oleh $receivedBy. Terima kasih atas kebaikannya Kak!',
                  time: 'Baru saja',
                ),
              ],
            )
          else
            c,
      ],
    );
    state = state.copyWith(
      notifications: [
        _notif(
          role: AppRole.donor,
          title: 'Bukti Penyerahan Donasi Diunggah!',
          preview: '${d.umkmName} telah mengunggah foto bukti selesai untuk ${d.id}.',
          body:
              'Alhamdulillah, ${d.portions} porsi ${d.foodName} telah diterima oleh $receivedBy di $location. Silakan cek halaman Bukti Selesai untuk melihat dokumentasi lengkapnya.',
          category: d.isFidyah ? 'Fidyah' : 'Donasi',
          target: '/donor/donation/${d.id}/proof',
        ),
        ...state.notifications,
      ],
    );
  }

  /// DON-20: rating & ulasan donatur untuk UMKM.
  void rateDonation(String id, int rating, String review) {
    _sync('Penilaian', (r) => r.rateOrder(id, rating, review), refresh: false);
    _updateDonation(
      id,
      (d) => d.proof == null
          ? d
          : d.copyWith(
              proof: d.proof!.copyWith(rating: rating, review: review),
            ),
    );
  }

  void _updateDonation(String id, Donation Function(Donation d) change) {
    state = state.copyWith(donations: [for (final d in state.donations) d.id == id ? change(d) : d]);
  }

  // ---------------------------------------------------------------- Produk UMKM
  FoodProduct addProduct(FoodProduct draft) {
    final id = SupabaseRepository.newUuid();
    final target = max(20, draft.stockAvailable);
    final product = FoodProduct(
      id: id,
      umkmId: state.myUmkmId,
      name: draft.name,
      category: draft.category,
      dietary: draft.dietary,
      pricePerPortion: draft.pricePerPortion,
      stockAvailable: draft.stockAvailable,
      dailyQuota: target,
      targetPortions: target,
      cookingTime: draft.cookingTime,
      expiryTime: draft.expiryTime,
      pickupWindow: draft.pickupWindow,
      description: draft.description,
      image: draft.image,
    );
    state = state.copyWith(products: [product, ...state.products]);
    _sync('Produk baru', (r) => r.upsertProduct(product));
    return product;
  }

  void updateProduct(String id, FoodProduct Function(FoodProduct p) change, {bool sync = true}) {
    state = state.copyWith(products: [for (final p in state.products) p.id == id ? change(p) : p]);
    final updated = state.foodById(id);
    if (sync && updated != null) _sync('Produk', (r) => r.upsertProduct(updated), refresh: false);
  }

  void deleteProduct(String id) {
    state = state.copyWith(products: state.products.where((p) => p.id != id).toList());
    _sync('Hapus produk', (r) => r.deleteProduct(id), refresh: false);
  }

  void toggleAvailability(String id) => updateProduct(id, (p) => p.copyWith(isAvailable: !p.isAvailable));

  void adjustStock(String id, int delta) =>
      updateProduct(id, (p) => p.copyWith(stockAvailable: max(0, p.stockAvailable + delta)));

  // ---------------------------------------------------------------- Permintaan makanan
  /// PEN-08: kirim permintaan → stok berkurang, kode `SHR-XXXX` dibuat, UMKM diberi notifikasi.
  FoodRequest submitFoodRequest() {
    final d = state.requestDraft;
    final food = state.foodById(d.foodId)!;
    final umkm = state.umkmById(food.umkmId)!;
    final ben = state.profileOf(AppRole.beneficiary);
    final id = _txCode('REQ');
    final code = _randId('SHR-', 1000, 8999);

    final req = FoodRequest(
      id: id,
      foodId: food.id,
      foodName: food.name,
      umkmId: umkm.id,
      umkmName: umkm.name,
      umkmAddress: umkm.address,
      beneficiaryName: ben.name,
      beneficiaryPhone: ben.phone,
      portions: d.portions,
      pickupSlot: d.pickupSlot,
      pickupCode: code,
      status: RequestStatus.submitted,
      createdAt: 'Baru saja',
      note: d.note,
    );

    state = state.copyWith(
      products: [
        for (final p in state.products)
          p.id == food.id ? p.copyWith(stockAvailable: max(0, p.stockAvailable - d.portions)) : p,
      ],
      requests: [req, ...state.requests],
      notifications: [
        _notif(
          role: AppRole.umkm,
          title: 'Permintaan Makanan Baru Masuk',
          preview: '${ben.name} mengajukan ${d.portions} porsi ${food.name}.',
          body: 'Permintaan baru $id untuk ${d.portions} porsi ${food.name} pada slot ${d.pickupSlot}.',
          category: 'Permintaan',
          target: '/umkm/requests/$id',
        ),
        ...state.notifications,
      ],
    );
    _sync('Permintaan makanan', (r) => r.requestFood(req));
    return req;
  }

  void approveRequest(String id) {
    final r = state.requestById(id);
    if (r == null) return;
    _sync('Persetujuan', (repo) => repo.updateRequestStatus(id, RequestStatus.approved));
    _setRequest(id, (r) => r.copyWith(status: RequestStatus.approved));
    state = state.copyWith(
      notifications: [
        _notif(
          role: AppRole.beneficiary,
          title: 'Permintaan Makanan Disetujui!',
          preview: '${r.umkmName} menyetujui ${r.portions} porsi ${r.foodName}.',
          body:
              'Permintaan ${r.id} telah disetujui. Silakan pantau status hingga siap diambil dengan kode ${r.pickupCode}.',
          category: 'Pengambilan',
          target: '/beneficiary/request/${r.id}/status',
        ),
        ...state.notifications,
      ],
    );
  }

  void rejectRequest(String id, String reason) {
    final r = state.requestById(id);
    if (r == null) return;
    _sync('Penolakan', (repo) => repo.updateRequestStatus(id, RequestStatus.rejected, reason: reason));
    _setRequest(id, (r) => r.copyWith(status: RequestStatus.rejected, rejectionReason: reason));
    // Porsi dikembalikan ke stok (di server dilakukan oleh RPC `update_request_status`).
    updateProduct(r.foodId, (p) => p.copyWith(stockAvailable: p.stockAvailable + r.portions), sync: false);
    state = state.copyWith(
      notifications: [
        _notif(
          role: AppRole.beneficiary,
          title: 'Permintaan Makanan Ditolak',
          preview: '${r.umkmName} tidak dapat memenuhi permintaan ${r.id}.',
          body: 'Mohon maaf, permintaan ${r.id} ditolak. Alasan: $reason',
          category: 'Pengambilan',
          target: '/beneficiary/request/${r.id}/status',
        ),
        ...state.notifications,
      ],
    );
  }

  void setRequestStatus(String id, RequestStatus status) {
    final r = state.requestById(id);
    if (r == null) return;
    _sync('Status permintaan', (repo) => repo.updateRequestStatus(id, status));
    _setRequest(id, (r) => r.copyWith(status: status));
    if (status == RequestStatus.ready) {
      state = state.copyWith(
        notifications: [
          _notif(
            role: AppRole.beneficiary,
            title: 'Makanan Siap Diambil!',
            preview: '${r.foodName} (${r.portions} porsi) siap diambil di ${r.umkmName}.',
            body:
                'Permintaan Anda (${r.id}) siap diambil. Tunjukkan kode pengambilan ${r.pickupCode} kepada kasir ${r.umkmName}.',
            category: 'Pengambilan',
            target: '/beneficiary/request/${r.id}/pickup',
          ),
          ...state.notifications,
        ],
      );
    }
  }

  void _setRequest(String id, FoodRequest Function(FoodRequest r) change) {
    state = state.copyWith(requests: [for (final r in state.requests) r.id == id ? change(r) : r]);
  }

  // ---------------------------------------------------------------- Notifikasi
  void markNotificationRead(String id) {
    if (state.notificationById(id)?.read == false) {
      _sync('Notifikasi', (r) => r.markNotificationRead(id), refresh: false);
    }
    state = state.copyWith(notifications: [for (final n in state.notifications) n.id == id ? n.markRead() : n]);
  }

  void markAllNotificationsRead(AppRole role) {
    _sync('Notifikasi', (r) => r.markAllNotificationsRead(), refresh: false);
    state = state.copyWith(notifications: [for (final n in state.notifications) n.role == role ? n.markRead() : n]);
  }

  // ---------------------------------------------------------------- Chat
  ChatThread? getOrCreateChat(String txId) {
    final existing = state.chatByTx(txId);
    if (existing != null) return existing;
    final d = state.donationById(txId);
    if (d == null) return null;
    final chat = ChatThread(
      id: 'chat-$txId',
      txId: txId,
      txType: d.isFidyah ? 'fidyah' : 'food',
      umkmId: d.umkmId,
      umkmName: d.umkmName,
      donorName: d.donorName,
      // Sapaan otomatis hanya untuk data contoh; akun asli mulai dari percakapan kosong.
      messages: [
        if (!_syncer.enabled)
          ChatMessage(
            id: 'msg-init-${DateTime.now().millisecondsSinceEpoch}',
            senderRole: AppRole.umkm,
            senderName: d.umkmName,
            text:
                'Halo Kak ${d.donorName}, terima kasih atas transaksi $txId (${d.foodName}). Silakan chat di sini jika ada pesan khusus ya.',
            time: 'Baru saja',
            read: true,
          ),
      ],
    );
    state = state.copyWith(chats: [chat, ...state.chats]);
    return chat;
  }

  void markChatRead(String txId, AppRole viewer) {
    if ((state.chatByTx(txId)?.unreadFor(viewer) ?? 0) > 0) {
      _sync('Chat', (r) => r.markChatRead(txId), refresh: false);
    }
    state = state.copyWith(
      chats: [
        for (final c in state.chats)
          if (c.txId == txId)
            c.copyWith(
              unreadForDonor: viewer == AppRole.donor ? 0 : null,
              unreadForUmkm: viewer == AppRole.umkm ? 0 : null,
              messages: [for (final m in c.messages) m.senderRole != viewer ? m.markRead() : m],
            )
          else
            c,
      ],
    );
  }

  void sendChatMessage(String txId, AppRole sender, String text, {bool autoReply = false}) {
    if (!autoReply) _sync('Pesan chat', (r) => r.sendChat(txId, sender, text), refresh: false);
    final now = DateTime.now();
    final time = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')} WIB';
    state = state.copyWith(
      chats: [
        for (final c in state.chats)
          if (c.txId == txId)
            c.copyWith(
              messages: [
                ...c.messages,
                ChatMessage(
                  id: 'msg-${now.microsecondsSinceEpoch}',
                  senderRole: sender,
                  senderName: sender == AppRole.umkm ? c.umkmName : c.donorName,
                  text: text,
                  time: time,
                  read: autoReply,
                ),
              ],
              unreadForDonor: sender == AppRole.umkm && !autoReply ? c.unreadForDonor + 1 : null,
              unreadForUmkm: sender == AppRole.donor ? c.unreadForUmkm + 1 : null,
            )
          else
            c,
      ],
    );
  }
}
