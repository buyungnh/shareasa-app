import 'app_role.dart';

/// Item di keranjang donasi multi-paket.
class CartItem {
  const CartItem({required this.productId, this.portions = 1});

  final String productId;
  final int portions;

  CartItem copyWith({String? productId, int? portions}) => CartItem(
        productId: productId ?? this.productId,
        portions: portions ?? this.portions,
      );
}

/// Pilihan kurir & logistik penyaluran / pengiriman.
class CourierOption {
  const CourierOption({
    required this.id,
    required this.name,
    required this.service,
    required this.eta,
    required this.fee,
    required this.scope,
    required this.codePrefix,
  });

  final String id;
  final String name;
  final String service;
  final String eta;
  final int fee;
  final String scope;
  final String codePrefix;

  static const List<CourierOption> options = [
    CourierOption(
      id: 'relawan',
      name: 'Relawan Shareasa',
      service: 'Penyaluran Komunitas',
      eta: 'Estimasi 40 menit',
      fee: 0,
      scope: 'Lokal',
      codePrefix: 'RLW',
    ),
    CourierOption(
      id: 'gosend',
      name: 'GoSend Instant',
      service: 'Kurir Instan Dalam Kota',
      eta: 'Estimasi 25 menit',
      fee: 12000,
      scope: 'Lokal',
      codePrefix: 'GSN',
    ),
    CourierOption(
      id: 'jne',
      name: 'JNE Reguler',
      service: 'Pengiriman Nasional',
      eta: '1–2 hari kerja',
      fee: 10000,
      scope: 'Nasional',
      codePrefix: 'JNE',
    ),
    CourierOption(
      id: 'jnt',
      name: 'J&T Express',
      service: 'Ekspedisi Nasional',
      eta: '1–2 hari kerja',
      fee: 11000,
      scope: 'Nasional',
      codePrefix: 'JNT',
    ),
    CourierOption(
      id: 'sicepat',
      name: 'SiCepat BEST',
      service: 'Ekspres Besok Sampai',
      eta: '1 hari kerja',
      fee: 14000,
      scope: 'Nasional',
      codePrefix: 'SCP',
    ),
    CourierOption(
      id: 'dhl',
      name: 'DHL Express',
      service: 'Pengiriman Internasional',
      eta: '2–4 hari kerja',
      fee: 85000,
      scope: 'Internasional',
      codePrefix: 'DHL',
    ),
  ];

  static CourierOption byId(String id) =>
      options.where((o) => o.id == id).firstOrNull ?? options.first;

  static CourierOption byName(String name) =>
      options.where((o) => o.name.toLowerCase() == name.toLowerCase()).firstOrNull ?? options.first;
}

/// Kode promo / voucher pemasaran digital.
class Voucher {
  const Voucher({
    required this.id,
    required this.code,
    required this.title,
    this.description = '',
    required this.discountType,
    required this.value,
    this.maxDiscount = 0,
    this.minOrder = 0,
    this.quota = 100,
    this.usedCount = 0,
    this.active = true,
    this.expiresAt = '',
  });

  final String id;
  final String code;
  final String title;
  final String description;

  /// `percent` | `fixed` | `free_shipping`
  final String discountType;
  final int value;
  final int maxDiscount;
  final int minOrder;
  final int quota;
  final int usedCount;
  final bool active;
  final String expiresAt;

  bool get isAvailable => active && (quota <= 0 || usedCount < quota);

  int calculateDiscount(int subtotal, int shippingFee) {
    if (!isAvailable || subtotal < minOrder) return 0;
    return switch (discountType) {
      'percent' => () {
          final raw = (subtotal * value / 100).round();
          if (maxDiscount > 0 && raw > maxDiscount) return maxDiscount;
          return raw > subtotal ? subtotal : raw;
        }(),
      'free_shipping' => shippingFee <= 0 ? 0 : (shippingFee > value ? value : shippingFee),
      _ => value > subtotal ? subtotal : value,
    };
  }

  String get badgeText => switch (discountType) {
        'percent' => 'Diskon $value%',
        'free_shipping' => 'Gratis Ongkir',
        _ => 'Potongan Rp $value',
      };

  Voucher copyWith({
    String? code,
    String? title,
    String? description,
    String? discountType,
    int? value,
    int? maxDiscount,
    int? minOrder,
    int? quota,
    int? usedCount,
    bool? active,
    String? expiresAt,
  }) =>
      Voucher(
        id: id,
        code: code ?? this.code,
        title: title ?? this.title,
        description: description ?? this.description,
        discountType: discountType ?? this.discountType,
        value: value ?? this.value,
        maxDiscount: maxDiscount ?? this.maxDiscount,
        minOrder: minOrder ?? this.minOrder,
        quota: quota ?? this.quota,
        usedCount: usedCount ?? this.usedCount,
        active: active ?? this.active,
        expiresAt: expiresAt ?? this.expiresAt,
      );
}

/// Ulasan & rating produk / UMKM dari pengguna.
class ProductReview {
  const ProductReview({
    required this.id,
    required this.productId,
    required this.umkmId,
    required this.authorName,
    required this.rating,
    required this.comment,
    required this.createdAt,
    this.userId = '',
    this.photoUrl = '',
    this.verified = true,
  });

  final String id;
  final String productId;
  final String umkmId;
  final String userId;
  final String authorName;
  final int rating;
  final String comment;
  final String photoUrl;
  final bool verified;
  final String createdAt;
}

/// Pengajuan retur / komplain pesanan (Keamanan & Legal).
class ReturnRequest {
  const ReturnRequest({
    required this.id,
    required this.code,
    required this.orderCode,
    required this.requesterName,
    required this.reason,
    required this.detail,
    required this.requestedSolution,
    required this.status,
    required this.createdAt,
    this.userId = '',
    this.adminNote = '',
  });

  final String id;
  final String code;
  final String orderCode;
  final String userId;
  final String requesterName;
  final String reason;
  final String detail;
  final String requestedSolution;

  /// `diajukan` | `diproses` | `disetujui` | `ditolak` | `selesai`
  final String status;
  final String adminNote;
  final String createdAt;

  ReturnRequest copyWith({String? status, String? adminNote}) => ReturnRequest(
        id: id,
        code: code,
        orderCode: orderCode,
        userId: userId,
        requesterName: requesterName,
        reason: reason,
        detail: detail,
        requestedSolution: requestedSolution,
        status: status ?? this.status,
        adminNote: adminNote ?? this.adminNote,
        createdAt: createdAt,
      );
}

/// Konten komunitas / cerita berbagi (Social Technology / UGC).
class CommunityPost {
  const CommunityPost({
    required this.id,
    required this.authorName,
    required this.authorRole,
    required this.title,
    required this.body,
    required this.tag,
    required this.likesCount,
    required this.createdAt,
    this.userId = '',
    this.photoUrl = '',
    this.likedByMe = false,
  });

  final String id;
  final String userId;
  final String authorName;
  final AppRole authorRole;
  final String title;
  final String body;
  final String tag;
  final String photoUrl;
  final int likesCount;
  final String createdAt;
  final bool likedByMe;

  CommunityPost copyWith({int? likesCount, bool? likedByMe}) => CommunityPost(
        id: id,
        userId: userId,
        authorName: authorName,
        authorRole: authorRole,
        title: title,
        body: body,
        tag: tag,
        photoUrl: photoUrl,
        likesCount: likesCount ?? this.likesCount,
        createdAt: createdAt,
        likedByMe: likedByMe ?? this.likedByMe,
      );
}

/// Ringkasan analitik e-commerce untuk Panel Admin (Traffic, Konversi, AOV).
class AdminAnalyticsSummary {
  const AdminAnalyticsSummary({
    this.trafficViews = 0,
    this.uniqueSessions = 0,
    this.productViews = 0,
    this.addToCartCount = 0,
    this.checkoutStarts = 0,
    this.completedOrders = 0,
    this.conversionRate = 0,
    this.aov = 0,
    this.totalGmv = 0,
    this.totalPortions = 0,
    this.totalUsers = 0,
    this.totalUmkm = 0,
    this.totalProducts = 0,
    this.lowStockProducts = 0,
    this.pendingReturns = 0,
    this.pendingPayments = 0,
    this.ordersByStatus = const {},
    this.ordersByPayment = const {},
  });

  final int trafficViews;
  final int uniqueSessions;
  final int productViews;
  final int addToCartCount;
  final int checkoutStarts;
  final int completedOrders;
  final double conversionRate;
  final int aov;
  final int totalGmv;
  final int totalPortions;
  final int totalUsers;
  final int totalUmkm;
  final int totalProducts;
  final int lowStockProducts;
  final int pendingReturns;
  final int pendingPayments;
  final Map<String, int> ordersByStatus;
  final Map<String, int> ordersByPayment;
}

/// Ringkasan akun pengguna untuk manajemen di Panel Admin.
class AdminUserSummary {
  const AdminUserSummary({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.role,
    this.city = '',
    this.points = 0,
    this.verified = false,
    this.createdAt = '',
  });

  final String id;
  final String name;
  final String email;
  final String phone;
  final AppRole role;
  final String city;
  final int points;
  final bool verified;
  final String createdAt;

  AdminUserSummary copyWith({bool? verified, AppRole? role}) => AdminUserSummary(
        id: id,
        name: name,
        email: email,
        phone: phone,
        role: role ?? this.role,
        city: city,
        points: points,
        verified: verified ?? this.verified,
        createdAt: createdAt,
      );
}
