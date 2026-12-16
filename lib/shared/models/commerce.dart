import '../../core/utils/shipping.dart';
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

  /// Hanya dua cara antar: GoSend atau diantar sendiri oleh vendor UMKM.
  /// [fee] = tarif dasar; ongkir sebenarnya dihitung per jarak & berat lewat [tariff].
  static const List<CourierOption> options = [
    CourierOption(
      id: 'gosend',
      name: 'GoSend',
      service: 'Kurir Instan Dalam Kota (Estimasi)',
      eta: 'Estimasi 25–45 menit',
      fee: 15000,
      scope: 'Maks. 15 km',
      codePrefix: 'GSN',
    ),
    CourierOption(
      id: 'vendor',
      name: 'Diantar Vendor',
      service: 'Diantar Sendiri oleh Mitra UMKM',
      eta: 'Estimasi 30–60 menit',
      fee: 10000,
      scope: 'Maks. 7 km',
      codePrefix: 'VDR',
    ),
  ];

  /// Tarif ongkir per km & berat untuk kurir ini.
  ShippingTariff get tariff => ShippingTariff.byId(id);

  /// Id lama (relawan, JNE, J&T, SiCepat, DHL) dialihkan ke GoSend.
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

/// Statistik produk terlaris di dasbor analitik UMKM.
class TopProductStat {
  const TopProductStat({
    required this.name,
    required this.portions,
    required this.revenue,
    required this.orders,
  });

  final String name;
  final int portions;
  final int revenue;
  final int orders;
}

/// Titik penjualan harian (7 hari terakhir) di dasbor analitik UMKM.
class DailySalesPoint {
  const DailySalesPoint({
    required this.date,
    required this.label,
    required this.revenue,
    required this.portions,
    required this.orders,
  });

  final String date;
  final String label;
  final int revenue;
  final int portions;
  final int orders;
}

/// Ringkasan analitik pembelian & penjualan untuk akun UMKM.
class UmkmAnalyticsSummary {
  const UmkmAnalyticsSummary({
    this.totalOrders = 0,
    this.paidOrders = 0,
    this.completedOrders = 0,
    this.pendingAccUmkm = 0,
    this.totalGmv = 0,
    this.netRevenue = 0,
    this.walletBalance = 0,
    this.totalWithdrawn = 0,
    this.totalPortions = 0,
    this.aov = 0,
    this.productViews = 0,
    this.addToCartCount = 0,
    this.conversionRate = 0,
    this.totalProducts = 0,
    this.lowStockProducts = 0,
    this.averageRating = 0,
    this.reviewCount = 0,
    this.topProducts = const [],
    this.dailyTrend = const [],
    this.ordersByStatus = const {},
    this.ordersByCourier = const {},
  });

  final int totalOrders;
  final int paidOrders;
  final int completedOrders;
  final int pendingAccUmkm;
  final int totalGmv;
  final int netRevenue;
  final int walletBalance;
  final int totalWithdrawn;
  final int totalPortions;
  final int aov;
  final int productViews;
  final int addToCartCount;
  final double conversionRate;
  final int totalProducts;
  final int lowStockProducts;
  final double averageRating;
  final int reviewCount;
  final List<TopProductStat> topProducts;
  final List<DailySalesPoint> dailyTrend;
  final Map<String, int> ordersByStatus;
  final Map<String, int> ordersByCourier;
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
