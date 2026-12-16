class Umkm {
  const Umkm({
    required this.id,
    required this.name,
    this.owner = '',
    this.category = '',
    this.address = '',
    this.area = '',
    this.distanceKm,
    this.lat,
    this.lng,
    this.rating = 0,
    this.totalDistributed = 0,
    this.openHours = '',
    this.phone = '',
    this.verified = false,
    this.halal = false,
    this.description = '',
    this.image = '',
    this.isOnline = false,
    this.lastActiveAt,
    this.ownerId,
  });

  /// Batas "masih aktif": vendor dianggap offline bila aplikasinya tidak mengirim
  /// tanda aktif selama ini, walau tombol Online masih menyala.
  static const activeWindow = Duration(minutes: 5);

  final String id;
  final String name;
  final String owner;
  final String category;
  final String address;
  final String area;
  /// Jarak dari lokasi pengguna (km), dihitung dari koordinat toko & GPS pengguna.
  /// `null` bila salah satunya belum diketahui (jarak tidak ditampilkan).
  final double? distanceKm;

  /// Koordinat toko (`umkm.lat`/`lng`). `null` bila penjual belum menyimpan lokasi toko.
  final double? lat;
  final double? lng;

  bool get hasLocation => lat != null && lng != null;
  final double rating;
  final int totalDistributed;
  final String openHours;
  final String phone;
  final bool verified;
  final bool halal;
  final String description;

  /// Path aset lokal (`assets/...`) atau URL gambar.
  final String image;

  /// Tombol Online/Offline yang dinyalakan penjual (`umkm.is_online`).
  final bool isOnline;

  /// ID profil pemilik toko (`umkm.owner_id`). `null` untuk UMKM seed tanpa pemilik.
  final String? ownerId;
  bool get hasOwner => ownerId != null && ownerId!.isNotEmpty;

  /// Tanda aktif terakhir dari aplikasi penjual (`umkm.terakhir_aktif`).
  /// `null` = belum pernah tercatat (data contoh): cukup ikut [isOnline].
  final DateTime? lastActiveAt;

  /// Vendor sedang aktif: tombol Online menyala DAN aplikasinya masih terbuka
  /// (tanda aktif terakhir paling lama [activeWindow] yang lalu).
  bool isActiveAt(DateTime now) =>
      isOnline && (lastActiveAt == null || now.difference(lastActiveAt!) <= activeWindow);

  bool get isActiveNow => isActiveAt(DateTime.now());

  Umkm copyWith({
    String? name,
    String? owner,
    String? category,
    String? address,
    String? area,
    String? openHours,
    String? phone,
    bool? halal,
    bool? verified,
    String? description,
    String? image,
    int? totalDistributed,
    double? lat,
    double? lng,
    double? distanceKm,
    bool clearDistance = false,
    bool? isOnline,
    DateTime? lastActiveAt,
    String? ownerId,
  }) {
    return Umkm(
      id: id,
      name: name ?? this.name,
      owner: owner ?? this.owner,
      category: category ?? this.category,
      address: address ?? this.address,
      area: area ?? this.area,
      distanceKm: clearDistance ? null : (distanceKm ?? this.distanceKm),
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      rating: rating,
      totalDistributed: totalDistributed ?? this.totalDistributed,
      openHours: openHours ?? this.openHours,
      phone: phone ?? this.phone,
      verified: verified ?? this.verified,
      halal: halal ?? this.halal,
      description: description ?? this.description,
      image: image ?? this.image,
      isOnline: isOnline ?? this.isOnline,
      lastActiveAt: lastActiveAt ?? this.lastActiveAt,
      ownerId: ownerId ?? this.ownerId,
    );
  }
}

class FoodProduct {
  const FoodProduct({
    required this.id,
    required this.umkmId,
    required this.name,
    this.category = 'Nasi Box',
    this.dietary = 'Halal',
    this.pricePerPortion = 0,
    this.stockAvailable = 0,
    this.dailyQuota = 0,
    this.fundedPortions = 0,
    this.targetPortions = 0,
    this.isAvailable = true,
    this.cookingTime = '',
    this.expiryTime = '',
    this.pickupWindow = '',
    this.description = '',
    this.image = 'assets/images/food/food_nasi_ayam.svg',
    this.galleryImages = const [],
    this.videoUrl = '',
    this.specs = const {},
    this.rating = 4.8,
    this.reviewCount = 0,
    this.weightGrams = defaultWeightGrams,
  });

  /// Berat per porsi bila penjual belum mengisinya (asumsi 1 nasi kotak ± 500 g).
  static const defaultWeightGrams = 500;

  final String id;
  final String umkmId;
  final String name;
  final String category;
  final String dietary;
  final int pricePerPortion;
  final int stockAvailable;
  final int dailyQuota;
  final int fundedPortions;
  final int targetPortions;
  final bool isAvailable;
  final String cookingTime;
  final String expiryTime;
  final String pickupWindow;
  final String description;
  final String image;
  final List<String> galleryImages;
  final String videoUrl;
  final Map<String, String> specs;
  final double rating;
  final int reviewCount;

  /// Berat per porsi (gram), dipakai menghitung ongkir (`products.berat_gram`).
  final int weightGrams;

  List<String> get allPhotos {
    final list = <String>[image, ...galleryImages].where((e) => e.trim().isNotEmpty).toList();
    return list.toSet().toList();
  }

  /// Progres pendanaan harian 0..1 (bar hijau di kartu donatur).
  double get fundingProgress =>
      targetPortions <= 0 ? 0 : (fundedPortions / targetPortions).clamp(0, 1).toDouble();

  int get fundingPercent => (fundingProgress * 100).round();

  bool get isClaimable => isAvailable && stockAvailable > 0;

  FoodProduct copyWith({
    String? name,
    String? category,
    String? dietary,
    int? pricePerPortion,
    int? stockAvailable,
    int? dailyQuota,
    int? fundedPortions,
    int? targetPortions,
    bool? isAvailable,
    String? cookingTime,
    String? expiryTime,
    String? pickupWindow,
    String? description,
    String? image,
    List<String>? galleryImages,
    String? videoUrl,
    Map<String, String>? specs,
    double? rating,
    int? reviewCount,
    int? weightGrams,
  }) {
    return FoodProduct(
      id: id,
      umkmId: umkmId,
      name: name ?? this.name,
      category: category ?? this.category,
      dietary: dietary ?? this.dietary,
      pricePerPortion: pricePerPortion ?? this.pricePerPortion,
      stockAvailable: stockAvailable ?? this.stockAvailable,
      dailyQuota: dailyQuota ?? this.dailyQuota,
      fundedPortions: fundedPortions ?? this.fundedPortions,
      targetPortions: targetPortions ?? this.targetPortions,
      isAvailable: isAvailable ?? this.isAvailable,
      cookingTime: cookingTime ?? this.cookingTime,
      expiryTime: expiryTime ?? this.expiryTime,
      pickupWindow: pickupWindow ?? this.pickupWindow,
      description: description ?? this.description,
      image: image ?? this.image,
      galleryImages: galleryImages ?? this.galleryImages,
      videoUrl: videoUrl ?? this.videoUrl,
      specs: specs ?? this.specs,
      rating: rating ?? this.rating,
      reviewCount: reviewCount ?? this.reviewCount,
      weightGrams: weightGrams ?? this.weightGrams,
    );
  }
}

/// Kategori & opsi tetap dari prototipe.
abstract final class CatalogOptions {
  static const foodCategories = ['Nasi Box', 'Sayur & Lauk', 'Mie & Bakso', 'Sarapan', 'Roti & Kue'];
  static const dietary = ['Halal', 'Vegetarian'];
  static const umkmCategories = [
    'Masakan Rumahan',
    'Warung Makan',
    'Warung Nasi',
    'Warung Prasmanan',
    'Nasi Campur',
    'Nasi Padang',
    'Mie Ayam',
    'Bakso & Mie Ayam',
    'Pecel & Rawon',
    'Nasi Box & Katering',
    'Warteg & Sayur',
    'Roti & Kue',
    'Sarapan',
  ];
  static const foodImages = {
    'assets/images/food/food_nasi_ayam.svg': 'Nasi Ayam',
    'assets/images/food/food_nasi_kuning.svg': 'Nasi Kuning',
    'assets/images/food/food_sayur_lodeh.svg': 'Sayur Lodeh',
    'assets/images/food/food_bubur_ayam.svg': 'Bubur Ayam',
    'assets/images/food/food_roti_kue.svg': 'Roti & Kue',
    'assets/images/food/food_fidyah_box.svg': 'Paket Box',
  };
}
