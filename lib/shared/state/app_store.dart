import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/formatters.dart';
import '../../core/utils/geo.dart' as geo;
import '../data/mock_seed.dart';
import '../data/supabase_mappers.dart';
import '../data/supabase_repository.dart';
import '../data/surabaya_directory.dart';
import '../data/sync_service.dart';
import '../models/models.dart';
import '../../core/utils/shipping.dart';
import '../../core/utils/payout.dart';

export '../../core/utils/shipping.dart';
export '../../core/utils/payout.dart';

/// Titik tujuan pengiriman (koordinat + nama tampilan).
typedef DeliveryPoint = ({double lat, double lng, String label});

/// Satu pesanan per toko UMKM: isi, berat, dan ongkir hasil hitung.
class ShipmentGroup {
  const ShipmentGroup({
    required this.umkmId,
    required this.umkmName,
    required this.items,
    required this.subtotal,
    required this.weightGrams,
    this.quote,
    this.problem,
  });

  final String umkmId;
  final String umkmName;
  final List<CartItem> items;
  final int subtotal;
  final int weightGrams;

  /// `null` bila ongkir belum bisa dihitung (lihat [problem]).
  final ShippingQuote? quote;

  /// Alasan pesanan belum bisa dikirim (lokasi kosong / di luar jangkauan).
  final String? problem;

  bool get ready => quote != null && problem == null;
  int get shippingFee => quote?.shippingFee ?? 0;
  int get serviceFee => quote?.serviceFee ?? 0;
}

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
    this.cart = const [],
    this.wishlistIds = const {},
    this.vouchers = const [],
    this.reviews = const [],
    this.returnRequests = const [],
    this.communityPosts = const [],
    this.adminUsers = const [],
    this.adminAnalytics,
    this.umkmAnalytics,
    this.payoutSettings = const PayoutSettings(),
    this.payoutBatches = const [],
    this.bankAccounts = const {},
    this.walletBalances = const {},
    this.walletTransferredTotals = const {},
    this.ratings = const [],
    this.reports = const [],
    this.localEventCounts = const {
      'page_view': 120,
      'product_view': 68,
      'add_to_cart': 29,
      'checkout_start': 16,
      'order_completed': 9,
      'search': 34,
      'share': 14,
    },
  });

  factory AppData.seed() {
    const defaultPayout = PayoutSettings();
    final seedBalances = <String, int>{};
    for (final d in MockSeed.donations) {
      if (d.paymentStatusDb == 'lunas' &&
          d.status != DonationStatus.cancelled &&
          d.payoutId.isEmpty &&
          d.umkmId.isNotEmpty) {
        final share = Payout.split(d, defaultPayout).vendorShare;
        if (share > 0) {
          seedBalances[d.umkmId] = (seedBalances[d.umkmId] ?? 0) + share;
        }
      }
    }
    return AppData(
      profiles: MockSeed.profiles,
      umkms: MockSeed.umkms,
      products: MockSeed.products,
      donations: MockSeed.donations,
      requests: MockSeed.requests,
      chats: MockSeed.chats,
      notifications: MockSeed.notifications,
      faqs: MockSeed.faqs,
      vouchers: MockSeed.vouchers,
      bankAccounts: MockSeed.bankAccounts,
      walletBalances: seedBalances,
      ratings: MockSeed.ratings,
      reports: MockSeed.reports,
      reviews: MockSeed.reviews,
      returnRequests: MockSeed.returnRequests,
      communityPosts: MockSeed.communityPosts,
      adminUsers: MockSeed.adminUsers,
      wishlistIds: const {'food-01', 'food-06'},
      donationDraft: DonationDraft(customPickupAddress: MockSeed.donorProfile.address),
      fidyahDraft: FidyahDraft(
        donorName: MockSeed.donorProfile.name,
        donorPhone: MockSeed.donorProfile.phone,
        niat: "Saya niat menunaikan fidyah untuk mengganti puasa Ramadhan karena Allah Ta'ala.",
      ),
    );
  }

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

  final List<CartItem> cart;
  final Set<String> wishlistIds;
  final List<Voucher> vouchers;
  final List<ProductReview> reviews;
  final List<ReturnRequest> returnRequests;
  final List<CommunityPost> communityPosts;
  final List<AdminUserSummary> adminUsers;
  final AdminAnalyticsSummary? adminAnalytics;
  final UmkmAnalyticsSummary? umkmAnalytics;

  // ---- pencairan dana ke dompet vendor
  final PayoutSettings payoutSettings;
  final List<PayoutBatch> payoutBatches;

  /// Rekening tujuan transfer per UMKM (umkmId → rekening).
  final Map<String, VendorBankAccount> bankAccounts;
  final Map<String, int> walletBalances;
  final Map<String, int> walletTransferredTotals;

  // ---- rating dua arah & laporan pengguna
  final List<TransactionRating> ratings;
  final List<UserReport> reports;
  final Map<String, int> localEventCounts;

  int get cartPortionsCount => cart.fold(0, (s, item) => s + item.portions);

  bool isWishlisted(String productId) => wishlistIds.contains(productId);

  List<ProductReview> reviewsForProduct(String productId) =>
      reviews.where((r) => r.productId == productId).toList();

  List<ProductReview> reviewsForUmkm(String umkmId) =>
      reviews.where((r) => r.umkmId == umkmId).toList();

  Voucher? voucherByCode(String code) {
    final upper = code.trim().toUpperCase();
    if (upper.isEmpty) return null;
    return vouchers.where((v) => v.code.toUpperCase() == upper && v.isAvailable).firstOrNull;
  }

  /// Rekomendasi produk terpersonalisasi untuk Donatur (berdasarkan riwayat, wishlist, & popularitas).
  List<FoodProduct> recommendedProductsForDonor({int limit = 8}) {
    final avail = products.where((p) => p.isAvailable && p.stockAvailable > 0).toList();
    if (avail.isEmpty) return const [];
    final favoredCats = <String>{
      for (final d in donations)
        if (d.foodId != null && foodById(d.foodId) != null) foodById(d.foodId)!.category,
      for (final wid in wishlistIds)
        if (foodById(wid) != null) foodById(wid)!.category,
    };
    final scored = [...avail];
    scored.sort((a, b) {
      int score(FoodProduct p) {
        var s = p.fundedPortions;
        if (wishlistIds.contains(p.id)) s += 100;
        if (favoredCats.contains(p.category)) s += 40;
        return s;
      }

      return score(b).compareTo(score(a));
    });
    return scored.take(limit).toList();
  }

  /// Ringkasan analitik real-time (dari server Supabase jika Admin online, atau dihitung dari state lokal).
  AdminAnalyticsSummary effectiveAnalytics() {
    if (adminAnalytics != null) return adminAnalytics!;
    final validOrders = donations.where((d) => d.status != DonationStatus.cancelled).toList();
    final gmv = validOrders.fold<int>(0, (s, d) => s + d.totalAmount);
    final portions = validOrders.fold<int>(0, (s, d) => s + d.portions);
    final aov = validOrders.isEmpty ? 0 : (gmv / validOrders.length).round();
    final traffic = max(1, localEventCounts['page_view'] ?? 120);
    final completedEv = max(validOrders.length, localEventCounts['order_completed'] ?? validOrders.length);
    final conv = double.parse(((completedEv / traffic) * 100).toStringAsFixed(2));
    final byStatus = <String, int>{};
    final byPay = <String, int>{};
    for (final d in donations) {
      byStatus[d.status.name] = (byStatus[d.status.name] ?? 0) + 1;
      byPay[d.paymentMethod] = (byPay[d.paymentMethod] ?? 0) + 1;
    }
    return AdminAnalyticsSummary(
      trafficViews: traffic,
      uniqueSessions: max(1, (traffic * 0.42).round()),
      productViews: localEventCounts['product_view'] ?? 68,
      addToCartCount: localEventCounts['add_to_cart'] ?? 29,
      checkoutStarts: localEventCounts['checkout_start'] ?? 16,
      completedOrders: validOrders.length,
      conversionRate: conv,
      aov: aov,
      totalGmv: gmv,
      totalPortions: portions,
      totalUsers: adminUsers.length,
      totalUmkm: umkms.length,
      totalProducts: products.length,
      lowStockProducts: products.where((p) => p.stockAvailable <= 5).length,
      pendingReturns: returnRequests.where((r) => r.status == 'diajukan' || r.status == 'diproses').length,
      pendingPayments: donations.where((d) => d.paymentConfirmationStatus == PaymentConfirmationStatus.awaitingConfirmation).length,
      ordersByStatus: byStatus,
      ordersByPayment: byPay,
    );
  }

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

  /// Data server: warung hanya bisa menerima pesanan bila sudah tertaut ke akun UMKM
  /// (`umkm.owner_id`). Tanpa akun, pesanan & notifikasinya tidak sampai ke siapa pun.
  /// Data demo (tanpa pemilik sama sekali) tetap bisa dipesan semua.
  bool get usesStoreAccounts => umkms.any((u) => u.hasOwner);

  /// Warung ini bisa menerima pesanan (punya akun UMKM yang akan menerima & memprosesnya).
  bool acceptsOrders(Umkm? u) => u != null && (!usesStoreAccounts || u.hasOwner);

  /// Makanan ini bisa dipesan (warungnya terhubung ke akun UMKM).
  bool foodAcceptsOrders(String? foodId) {
    final f = foodById(foodId);
    return f != null && acceptsOrders(umkmById(f.umkmId));
  }

  static const notConnectedMessage =
      'Warung ini belum terhubung ke akun UMKM di Shareasa, jadi pesanan belum bisa diterima. Pilih warung lain.';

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

  // ---------------------------------------------------------------- ongkir
  /// Titik tujuan pengiriman untuk hitung jarak: lembaga penerima yang dipilih,
  /// atau lokasi pengguna (GPS / titik kampus). `null` = belum ada titik tujuan.
  DeliveryPoint? deliveryPointFor(String targetRecipientId) {
    final r = SurabayaDirectory.recipientById(targetRecipientId);
    if (r != null) return (lat: r.lat, lng: r.lng, label: r.name);
    final me = userLocation;
    if (me != null) return (lat: me.lat, lng: me.lng, label: 'Lokasi Anda');
    return null;
  }

  /// Rincian pengiriman per toko untuk [items] (keranjang / satu paket):
  /// satu toko = satu pesanan = satu ongkir + satu biaya layanan.
  List<ShipmentGroup> shipmentsFor(
    List<CartItem> items, {
    required String courierId,
    required String targetRecipientId,
  }) {
    final tariff = ShippingTariff.byId(courierId);
    final dest = deliveryPointFor(targetRecipientId);
    final byUmkm = <String, List<CartItem>>{};
    for (final item in items) {
      final food = foodById(item.productId);
      if (food == null) continue;
      byUmkm.putIfAbsent(food.umkmId, () => []).add(item);
    }
    return [
      for (final entry in byUmkm.entries)
        () {
          final umkm = umkmById(entry.key);
          var subtotal = 0;
          var weight = 0;
          for (final item in entry.value) {
            final f = foodById(item.productId)!;
            subtotal += f.pricePerPortion * item.portions;
            weight += f.weightGrams * item.portions;
          }
          ShippingQuote? quote;
          String? problem;
          if (!acceptsOrders(umkm)) {
            problem = '${umkm?.name ?? 'Warung ini'} belum terhubung ke akun UMKM, jadi pesanan tidak akan '
                'sampai ke warung. Hapus dari keranjang lalu pilih warung lain.';
          } else if (umkm == null || !umkm.hasLocation) {
            problem = 'Lokasi toko ${umkm?.name ?? ''} belum diatur, ongkir belum bisa dihitung.';
          } else if (dest == null) {
            problem = 'Pilih lembaga tujuan atau aktifkan lokasi untuk menghitung ongkir.';
          } else {
            quote = tariff.quote(
              distanceKm: geo.distanceKm(umkm.lat!, umkm.lng!, dest.lat, dest.lng),
              weightGrams: weight,
            );
            if (quote.outOfRange) {
              problem = '${tariff.name} hanya sampai ${tariff.maxKm.toStringAsFixed(0)} km '
                  '(jarak ${geo.formatDistance(quote.distanceKm)}). Pilih kurir lain atau tujuan lebih dekat.';
            }
          }
          return ShipmentGroup(
            umkmId: entry.key,
            umkmName: umkm?.name ?? '-',
            items: entry.value,
            subtotal: subtotal,
            weightGrams: weight,
            quote: quote,
            problem: problem,
          );
        }(),
    ];
  }
  Donation? donationById(String? id) => _firstWhere(donations, (d) => d.id == id);
  FoodRequest? requestById(String? id) => _firstWhere(requests, (r) => r.id == id);
  ChatThread? chatByTx(String? txId, [ChatChannelType? channel]) => _firstWhere(
        chats,
        (c) => (c.txId == txId || c.requestId == txId) && (channel == null || c.channelType == channel),
      );
  ChatThread? chatByRemoteId(String? remoteId) =>
      remoteId == null ? null : _firstWhere(chats, (c) => c.remoteChatId == remoteId || c.id == remoteId);
  AppNotification? notificationById(String? id) => _firstWhere(notifications, (n) => n.id == id);

  List<FoodProduct> productsOfUmkm(String umkmId) => products.where((p) => p.umkmId == umkmId).toList();

  int unreadNotifications(AppRole role) => notifications.where((n) => n.role == role && !n.read).length;

  int unreadChats(AppRole role) => chats.where((c) => c.involves(role)).fold(0, (sum, c) => sum + c.unreadFor(role));

  // ---------------------------------------------------------------- dompet & pencairan
  RevenueSplit splitOf(Donation d) => Payout.split(d, payoutSettings);

  /// Tagihan satu pesanan menurut aturan pajak yang berlaku (satu-satunya rumus total).
  OrderCharges chargesFor({
    required int food,
    int shipping = 0,
    int adminFee = 0,
    int discount = 0,
    bool fidyah = false,
  }) =>
      OrderCharges.compute(
        food: food,
        shipping: shipping,
        adminFee: adminFee,
        discount: discount,
        settings: payoutSettings,
        fidyah: fidyah,
      );

  /// Tagihan per item keranjang — urutan sama persis dengan pesanan yang dibuat
  /// [AppStore.checkoutCart]. Ongkir, biaya admin & PPN-nya ada di item pertama tiap toko;
  /// diskon voucher dialokasikan berurutan.
  List<OrderCharges> cartCharges(List<ShipmentGroup> groups, {int discount = 0}) {
    final lines = <OrderCharges>[];
    for (final g in groups) {
      var first = true;
      for (final item in g.items) {
        final food = foodById(item.productId);
        if (food == null) continue;
        lines.add(
          chargesFor(
            food: food.pricePerPortion * item.portions,
            shipping: first ? g.shippingFee : 0,
            adminFee: first ? g.serviceFee : 0,
          ),
        );
        first = false;
      }
    }
    return OrderCharges.allocateDiscount(lines, discount);
  }

  /// Pesanan yang akan ikut dicairkan pada jadwal berikutnya.
  List<Donation> payoutEligible({String? umkmId}) => donations
      .where((d) => (umkmId == null || d.umkmId == umkmId) && Payout.isEligible(d, payoutSettings))
      .toList();

  /// Pesanan Lunas yang belum memenuhi syarat cair (mis. belum selesai disalurkan).
  List<Donation> payoutWaiting(String umkmId) => donations
      .where((d) =>
          d.umkmId == umkmId &&
          !d.isPaidOut &&
          d.status != DonationStatus.cancelled &&
          d.paymentConfirmationStatus == PaymentConfirmationStatus.confirmed &&
          !Payout.isEligible(d, payoutSettings))
      .toList();

  List<PayoutBatch> payoutBatchesOf(String umkmId) => payoutBatches.where((b) => b.umkmId == umkmId).toList();

  /// Saldo rekening Shareasa vendor (otomatis terisi saat pembayaran Lunas).
  int walletBalance(String umkmId) {
    if (walletBalances.containsKey(umkmId)) return walletBalances[umkmId]!;
    return payoutBatchesOf(umkmId).where((b) => !b.isTransferred).fold(0, (s, b) => s + b.amount);
  }

  /// Total yang sudah dicairkan ke rekening vendor.
  int walletTransferred(String umkmId) {
    if (walletTransferredTotals.containsKey(umkmId)) return walletTransferredTotals[umkmId]!;
    return payoutBatchesOf(umkmId).where((b) => b.isTransferred).fold(0, (s, b) => s + b.amount);
  }

  /// Pesanan milik [umkmId] yang sudah Lunas dan dananya masuk ke saldo dompet.
  List<Donation> walletCreditedOrders(String umkmId) => donations
      .where(
        (d) =>
            d.umkmId == umkmId &&
            d.status != DonationStatus.cancelled &&
            (d.creditedToWallet || d.paymentConfirmationStatus == PaymentConfirmationStatus.confirmed),
      )
      .toList();

  /// Pesanan milik [umkmId] yang masih menunggu ACC dari pemilik UMKM.
  List<Donation> pendingPaymentAccFor(String umkmId) =>
      donations.where((d) => d.umkmId == umkmId && d.needsUmkmPaymentAcc).toList();

  /// Ringkasan analitik pembelian & penjualan khusus toko [umkmId].
  UmkmAnalyticsSummary effectiveUmkmAnalytics(String umkmId) {
    if (umkmAnalytics != null && umkmId == myUmkmId) return umkmAnalytics!;
    final storeOrders = donations.where((d) => d.umkmId == umkmId && d.status != DonationStatus.cancelled).toList();
    final paidOrders = storeOrders.where((d) => d.isFullyPaymentConfirmed).toList();
    final completedOrders = storeOrders.where((d) => d.status == DonationStatus.completed).toList();
    final pendingAcc = storeOrders.where((d) => d.needsUmkmPaymentAcc).length;
    final totalGmv = storeOrders.fold<int>(0, (s, d) => s + d.totalAmount);
    final netRevenue = paidOrders.fold<int>(0, (s, d) => s + (d.vendorShareAmount ?? splitOf(d).vendorShare));
    final totalPortions = storeOrders.fold<int>(0, (s, d) => s + d.portions);
    final aov = storeOrders.isEmpty ? 0 : (totalGmv / storeOrders.length).round();

    final myProducts = productsOfUmkm(umkmId);
    final myReviews = reviewsForUmkm(umkmId);
    final avgRating = myReviews.isEmpty
        ? (umkmById(umkmId)?.rating ?? 0)
        : double.parse((myReviews.fold<int>(0, (s, r) => s + r.rating) / myReviews.length).toStringAsFixed(1));

    final productViews = localEventCounts['product_view'] ?? 0;
    final addToCart = localEventCounts['add_to_cart'] ?? 0;
    final conv = productViews > 0 ? double.parse(((storeOrders.length / productViews) * 100).toStringAsFixed(2)) : 0.0;

    final byProduct = <String, ({int portions, int revenue, int orders})>{};
    final byStatus = <String, int>{};
    final byCourier = <String, int>{};
    for (final d in donations.where((x) => x.umkmId == umkmId)) {
      byStatus[d.status.name] = (byStatus[d.status.name] ?? 0) + 1;
      final courier = d.courier.trim().isEmpty ? 'Lainnya' : d.courier.trim();
      byCourier[courier] = (byCourier[courier] ?? 0) + 1;
    }
    for (final d in storeOrders) {
      final prev = byProduct[d.foodName];
      byProduct[d.foodName] = (
        portions: (prev?.portions ?? 0) + d.portions,
        revenue: (prev?.revenue ?? 0) + d.totalAmount,
        orders: (prev?.orders ?? 0) + 1,
      );
    }
    final topProducts = [
      for (final e in byProduct.entries)
        TopProductStat(name: e.key, portions: e.value.portions, revenue: e.value.revenue, orders: e.value.orders),
    ]..sort((a, b) => b.portions.compareTo(a.portions));

    final nowRaw = DateTime.now();
    final now = DateTime(nowRaw.year, nowRaw.month, nowRaw.day);
    final dailyTrend = <DailySalesPoint>[];
    for (var i = 6; i >= 0; i--) {
      final day = now.subtract(Duration(days: i));
      final dateStr =
          '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
      final label = '${day.day.toString().padLeft(2, '0')}/${day.month.toString().padLeft(2, '0')}';
      if (i == 0 && storeOrders.isNotEmpty) {
        dailyTrend.add(
          DailySalesPoint(
            date: dateStr,
            label: label,
            revenue: totalGmv,
            portions: totalPortions,
            orders: storeOrders.length,
          ),
        );
      } else {
        dailyTrend.add(DailySalesPoint(date: dateStr, label: label, revenue: 0, portions: 0, orders: 0));
      }
    }

    return UmkmAnalyticsSummary(
      totalOrders: storeOrders.length,
      paidOrders: paidOrders.length,
      completedOrders: completedOrders.length,
      pendingAccUmkm: pendingAcc,
      totalGmv: totalGmv,
      netRevenue: netRevenue,
      walletBalance: walletBalance(umkmId),
      totalWithdrawn: walletTransferred(umkmId),
      totalPortions: totalPortions,
      aov: aov,
      productViews: productViews,
      addToCartCount: addToCart,
      conversionRate: conv,
      totalProducts: myProducts.length,
      lowStockProducts: myProducts.where((p) => p.stockAvailable <= 5).length,
      averageRating: avgRating,
      reviewCount: myReviews.length,
      topProducts: topProducts.take(5).toList(),
      dailyTrend: dailyTrend,
      ordersByStatus: byStatus,
      ordersByCourier: byCourier,
    );
  }

  /// Estimasi yang masuk dompet vendor pada pencairan berikutnya.
  int walletUpcoming(String umkmId) =>
      payoutEligible(umkmId: umkmId).fold(0, (s, d) => s + splitOf(d).vendorShare);

  /// Rekening tujuan pencairan. Mode uji: rekening percobaan yang sama untuk semua UMKM.
  VendorBankAccount bankAccountOf(String umkmId) => payoutSettings.testMode
      ? VendorBankAccount.testAccount(umkmById(umkmId)?.name ?? '')
      : bankAccounts[umkmId] ?? const VendorBankAccount();

  /// Dana Lunas yang masih DITAHAN Shareasa (escrow) — pesanan belum selesai sampai
  /// ke penerima sehingga belum boleh cair ke UMKM. `umkmId == null` = semua vendor.
  List<Donation> escrowHeldOrders({String? umkmId}) => donations
      .where((d) =>
          (umkmId == null || d.umkmId == umkmId) &&
          d.umkmId.isNotEmpty &&
          !d.isPaidOut &&
          d.status != DonationStatus.cancelled &&
          d.status != DonationStatus.completed &&
          d.paymentConfirmationStatus == PaymentConfirmationStatus.confirmed)
      .toList();

  /// Total bagian vendor yang sedang ditahan Shareasa.
  int escrowHeldAmount({String? umkmId}) =>
      escrowHeldOrders(umkmId: umkmId).fold(0, (s, d) => s + splitOf(d).vendorShare);

  // ---------------------------------------------------------------- rating & laporan
  /// Pihak lain dalam transaksi [txId] yang bisa dinilai / dilaporkan oleh [viewer],
  /// serta apakah transaksi sudah selesai (rating hanya setelah selesai).
  ({List<FeedbackParty> parties, bool completed})? feedbackContext(String txId, AppRole viewer) {
    final d = donationById(txId);
    if (d != null) {
      return (
        parties: [
          if (viewer != AppRole.donor) FeedbackParty(role: AppRole.donor, name: d.donorName),
          if (viewer != AppRole.umkm && d.umkmId.isNotEmpty)
            FeedbackParty(role: AppRole.umkm, name: d.umkmName, id: d.umkmId),
          if (viewer != AppRole.beneficiary && d.hasBeneficiary)
            FeedbackParty(role: AppRole.beneficiary, name: d.beneficiaryName),
        ],
        completed: d.status == DonationStatus.completed,
      );
    }
    final r = requestById(txId);
    if (r != null) {
      return (
        parties: [
          if (viewer != AppRole.umkm) FeedbackParty(role: AppRole.umkm, name: r.umkmName, id: r.umkmId),
          if (viewer != AppRole.beneficiary) FeedbackParty(role: AppRole.beneficiary, name: r.beneficiaryName),
          if (viewer != AppRole.donor && r.hasLinkedDonor) FeedbackParty(role: AppRole.donor, name: r.donorName),
        ],
        completed: r.status == RequestStatus.received,
      );
    }
    return null;
  }

  TransactionRating? ratingFor(String txId, AppRole from, AppRole to) =>
      _firstWhere(ratings, (r) => r.txId == txId && r.fromRole == from && r.toRole == to);

  /// Rating yang diterima akun dengan peran [role].
  List<TransactionRating> ratingsReceived(AppRole role) => ratings
      .where((r) => r.toRole == role && (role != AppRole.umkm || r.toId.isEmpty || r.toId == myUmkmId))
      .toList();

  List<TransactionRating> ratingsGiven(AppRole role) => ratings.where((r) => r.fromRole == role).toList();

  /// Rata-rata bintang (0 bila belum ada).
  static double averageStars(List<TransactionRating> list) =>
      list.isEmpty ? 0 : list.fold<int>(0, (s, r) => s + r.stars) / list.length;

  List<UserReport> reportsBy(AppRole role) => reports.where((r) => r.reporterRole == role).toList();

  /// Laporan yang sudah dibuat [from] terhadap [to] pada transaksi [txId] dan masih diproses.
  UserReport? openReportFor(String txId, AppRole from, AppRole to) => _firstWhere(
        reports,
        (r) => r.txId == txId && r.reporterRole == from && r.reportedRole == to && r.status.isOpen,
      );

  // ---------------------------------------------------------------- analitik penjualan UMKM
  /// Pesanan yang dihitung sebagai penjualan: tidak batal & pembayarannya sah
  /// (Lunas, atau simulasi pada data contoh).
  List<Donation> salesOf(String umkmId) => donations
      .where((d) =>
          d.umkmId == umkmId &&
          d.status != DonationStatus.cancelled &&
          (d.paymentConfirmationStatus == PaymentConfirmationStatus.confirmed ||
              d.paymentConfirmationStatus == PaymentConfirmationStatus.simulated ||
              d.paymentConfirmationStatus == PaymentConfirmationStatus.notRequired))
      .toList();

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
    List<CartItem>? cart,
    Set<String>? wishlistIds,
    List<Voucher>? vouchers,
    List<ProductReview>? reviews,
    List<ReturnRequest>? returnRequests,
    List<CommunityPost>? communityPosts,
    List<AdminUserSummary>? adminUsers,
    AdminAnalyticsSummary? adminAnalytics,
    bool clearAdminAnalytics = false,
    UmkmAnalyticsSummary? umkmAnalytics,
    bool clearUmkmAnalytics = false,
    PayoutSettings? payoutSettings,
    List<PayoutBatch>? payoutBatches,
    Map<String, VendorBankAccount>? bankAccounts,
    Map<String, int>? walletBalances,
    Map<String, int>? walletTransferredTotals,
    List<TransactionRating>? ratings,
    List<UserReport>? reports,
    Map<String, int>? localEventCounts,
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
      cart: cart ?? this.cart,
      wishlistIds: wishlistIds ?? this.wishlistIds,
      vouchers: vouchers ?? this.vouchers,
      reviews: reviews ?? this.reviews,
      returnRequests: returnRequests ?? this.returnRequests,
      communityPosts: communityPosts ?? this.communityPosts,
      adminUsers: adminUsers ?? this.adminUsers,
      adminAnalytics: clearAdminAnalytics ? null : (adminAnalytics ?? this.adminAnalytics),
      umkmAnalytics: clearUmkmAnalytics ? null : (umkmAnalytics ?? this.umkmAnalytics),
      localEventCounts: localEventCounts ?? this.localEventCounts,
      payoutSettings: payoutSettings ?? this.payoutSettings,
      payoutBatches: payoutBatches ?? this.payoutBatches,
      bankAccounts: bankAccounts ?? this.bankAccounts,
      walletBalances: walletBalances ?? this.walletBalances,
      walletTransferredTotals: walletTransferredTotals ?? this.walletTransferredTotals,
      ratings: ratings ?? this.ratings,
      reports: reports ?? this.reports,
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

  // ---------------------------------------------------------------- status online vendor
  Umkm? get myStore => state.umkmById(state.myUmkmId);

  /// Penjual menyalakan / mematikan status Online tokonya.
  void setStoreOnline(bool online) {
    final id = state.myUmkmId;
    updateUmkmPresence(id, isOnline: online, lastActiveAt: DateTime.now());
    _sync('Status toko', (r) => r.setStoreOnline(id, online), refresh: false);
  }

  /// Tanda aktif berkala dari aplikasi penjual (selama toko Online).
  void touchStoreActive() {
    final id = state.myUmkmId;
    updateUmkmPresence(id, lastActiveAt: DateTime.now());
    _sync('Tanda aktif toko', (r) => r.touchStoreActive(id), refresh: false);
  }

  /// Perbarui status Online/terakhir aktif satu UMKM (lokal / dari Realtime).
  void updateUmkmPresence(String umkmId, {bool? isOnline, DateTime? lastActiveAt}) {
    if (state.umkmById(umkmId) == null) return;
    state = state.copyWith(
      umkms: [
        for (final u in state.umkms)
          if (u.id == umkmId) u.copyWith(isOnline: isOnline, lastActiveAt: lastActiveAt) else u,
      ],
    );
  }

  /// Gabungkan katalog UMKM & menu publik dari Supabase ke state saat ini
  /// (dipakai agar daftar 13+ UMKM nyata Surabaya Timur & menunya langsung tampil
  /// dari Supabase bahkan sebelum login penuh / saat mode demo).
  void mergeRemoteCatalog(
    List<Umkm> remoteUmkms,
    List<FoodProduct> remoteProducts, {
    List<Voucher> vouchers = const [],
    List<ProductReview> reviews = const [],
    List<CommunityPost> posts = const [],
  }) {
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
      vouchers: vouchers.isNotEmpty ? vouchers : null,
      reviews: reviews.isNotEmpty ? reviews : null,
      communityPosts: posts.isNotEmpty ? posts : null,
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
      vouchers: s.vouchers.isNotEmpty ? s.vouchers : state.vouchers,
      reviews: s.reviews,
      returnRequests: s.returnRequests,
      communityPosts: s.communityPosts,
      wishlistIds: s.wishlistIds,
      adminUsers: s.adminUsers,
      adminAnalytics: s.adminAnalytics,
      clearAdminAnalytics: s.adminAnalytics == null,
      umkmAnalytics: s.umkmAnalytics,
      clearUmkmAnalytics: s.umkmAnalytics == null,
      payoutSettings: s.payoutSettings,
      payoutBatches: s.payoutBatches,
      bankAccounts: s.bankAccounts,
      walletBalances: s.walletBalances,
      walletTransferredTotals: s.walletTransferredTotals,
      ratings: s.ratings,
      reports: s.reports,
      donationDraft: s.products.any((p) => p.id == state.donationDraft.foodId) || firstFood == null
          ? null
          : state.donationDraft.copyWith(foodId: firstFood.id),
      fidyahDraft: () {
        // Warung fidyah default harus yang terhubung ke akun UMKM (lihat [AppData.acceptsOrders]).
        final owned = s.umkms.any((u) => u.hasOwner);
        bool ok(Umkm u) => !owned || u.hasOwner;
        if (s.umkms.isEmpty || s.umkms.any((u) => u.id == state.fidyahDraft.umkmId && ok(u))) return null;
        return state.fidyahDraft.copyWith(umkmId: (s.umkms.where(ok).firstOrNull ?? s.umkms.first).id);
      }(),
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

  // ---------------------------------------------------------------- Pencairan harian
  String? _lastAutoPayoutDate;

  static String _ymd(DateTime t) =>
      '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

  /// Pencairan harian: bagian vendor dari pesanan yang memenuhi syarat dipindahkan ke
  /// saldo dompet vendor (satu batch per vendor). Admin lalu mentransfer manual.
  /// Untuk akun asli, pencairan dijalankan server (`jalankan_pencairan_harian`, pg_cron).
  List<PayoutBatch> runDailyPayout({DateTime? now}) {
    final batches = _cairkan(now: now);
    if (batches.isNotEmpty) _sync('Pencairan harian', (r) => r.runDailyPayout());
    return batches;
  }

  /// Memindahkan bagian vendor dari pesanan yang memenuhi syarat ke saldo dompet.
  /// [onlyUmkmId]: hanya toko ini (klaim vendor pada mode uji, tanpa minimum cair).
  List<PayoutBatch> _cairkan({DateTime? now, String? onlyUmkmId}) {
    final claimed = onlyUmkmId != null;
    final at = now ?? DateTime.now();
    final s = state.payoutSettings;
    final byUmkm = <String, List<Donation>>{};
    for (final d in state.payoutEligible(umkmId: onlyUmkmId)) {
      byUmkm.putIfAbsent(d.umkmId, () => []).add(d);
    }
    final date = _ymd(at);
    final batches = <PayoutBatch>[];
    for (final entry in byUmkm.entries) {
      final splits = [for (final d in entry.value) state.splitOf(d)];
      final amount = splits.fold<int>(0, (t, x) => t + x.vendorShare);
      // Saldo di bawah minimum dibawa ke pencairan hari berikutnya.
      if (amount <= 0 || (!claimed && amount < s.minPayout)) continue;
      final umkm = state.umkmById(entry.key);
      batches.add(
        PayoutBatch(
          id: 'PAY-${date.replaceAll('-', '')}-${entry.key}-${_rand.nextInt(9000) + 1000}',
          umkmId: entry.key,
          umkmName: umkm?.name ?? entry.value.first.umkmName,
          date: date,
          amount: amount,
          orderIds: [for (final d in entry.value) d.id],
          commissionTotal: splits.fold(0, (t, x) => t + x.commission),
          platformTotal: splits.fold(0, (t, x) => t + x.platformShare),
          adminTaxTotal: splits.fold(0, (t, x) => t + x.adminTax),
          foodTaxTotal: splits.fold(0, (t, x) => t + x.foodTax),
          // Mode uji: klaim vendor langsung tercatat cair ke rekening percobaan.
          status: claimed ? PayoutBatchStatus.transferred : PayoutBatchStatus.pendingTransfer,
          transferredAt: claimed ? 'Baru saja' : '',
          note: claimed ? 'Cair langsung ke rekening percobaan (mode uji, bukan transfer sungguhan)' : '',
        ),
      );
    }
    if (batches.isEmpty) return const [];
    final batchOf = {for (final b in batches) for (final id in b.orderIds) id: b.id};
    final myUmkm = state.myUmkmId;
    final mine = batches.where((b) => b.umkmId == myUmkm).toList();
    state = state.copyWith(
      payoutBatches: [...batches, ...state.payoutBatches],
      donations: [
        for (final d in state.donations)
          if (batchOf[d.id] case final id?) d.copyWith(payoutId: id, paidOutAt: date) else d,
      ],
      notifications: [
        for (final b in mine)
          _notif(
            role: AppRole.umkm,
            title: claimed ? 'Dana Cair (Percobaan): ${formatRupiah(b.amount)}' : 'Dana Cair ke Dompet: ${formatRupiah(b.amount)}',
            preview: claimed
                ? '${b.orderCount} pesanan cair ke rekening percobaan.'
                : '${b.orderCount} pesanan dicairkan pukul ${s.timeLabel}.',
            body: claimed
                ? 'Bagian Anda dari ${b.orderCount} pesanan (${b.id}) langsung cair ke rekening percobaan '
                    '(mode uji, bukan transfer uang sungguhan).'
                : 'Bagian Anda dari ${b.orderCount} pesanan (${b.id}) sudah masuk dompet. '
                'Admin Shareasa akan mentransfer ke rekening Anda.',
            category: 'Pembayaran',
            target: '/umkm/wallet',
          ),
        ...state.notifications,
      ],
    );
    return batches;
  }

  /// Dipanggil berkala: menjalankan pencairan otomatis saat jam cair tiba
  /// (hanya mode lokal/demo; akun asli dijalankan pg_cron di server).
  List<PayoutBatch> autoPayoutTick(DateTime now) {
    final s = state.payoutSettings;
    if (!s.enabled) return const [];
    final today = _ymd(now);
    final due = DateTime(now.year, now.month, now.day, s.payoutHour, s.payoutMinute);
    if (now.isBefore(due) || _lastAutoPayoutDate == today) return const [];
    _lastAutoPayoutDate = today;
    return runDailyPayout(now: now);
  }

  // ------------------------------------------------ MODE UJI: klaim dana oleh vendor
  /// Kapan timer mundur mulai, per toko: saat dana siap cair pertama kali terlihat.
  final Map<String, DateTime> _claimTimerStart = {};

  /// Waktu dana toko [umkmId] boleh diklaim pada mode uji; `null` bila belum ada dana
  /// yang siap cair. Timer mulai saat dana pertama kali terlihat lalu berjalan
  /// [PayoutSettings.testClaimDelay].
  DateTime? claimReadyAt(String umkmId, {DateTime? now}) {
    if (state.walletUpcoming(umkmId) <= 0) {
      _claimTimerStart.remove(umkmId);
      return null;
    }
    final start = _claimTimerStart.putIfAbsent(umkmId, () => now ?? DateTime.now());
    return start.add(PayoutSettings.testClaimDelay);
  }

  /// Vendor mengeklaim dananya ke dompet (hanya saat mode uji & timer habis).
  /// Mengembalikan pesan hasil untuk ditampilkan.
  Future<({bool ok, String message})> claimPayout(String umkmId, {DateTime? now}) async {
    final at = now ?? DateTime.now();
    if (!state.payoutSettings.testMode) {
      return (ok: false, message: 'Klaim dana hanya tersedia saat Mode Uji pencairan dinyalakan Admin.');
    }
    final ready = claimReadyAt(umkmId, now: at);
    if (ready == null) return (ok: false, message: 'Belum ada dana yang siap dicairkan.');
    if (at.isBefore(ready)) return (ok: false, message: 'Tunggu timer selesai dulu ya.');

    final repo = ref.read(supabaseRepositoryProvider);
    if (_syncer.enabled && repo != null) {
      // Akun asli: server yang mencairkan (cek mode uji, pemilik toko & timer 1 menit).
      try {
        final id = await repo.claimPayout();
        await _syncer.refresh();
        _claimTimerStart.remove(umkmId);
        return id == null
            ? (ok: false, message: 'Dana belum bisa diklaim di server. Coba lagi sebentar lagi.')
            : (ok: true, message: 'Dana langsung cair ke rekening percobaan ($id).');
      } catch (e) {
        final msg = '$e';
        if (msg.contains('PGRST202') || msg.contains('umkm_klaim_pencairan')) {
          return (
            ok: false,
            message: 'Fungsi klaim belum dipasang di server. Jalankan SQL migrasi mode uji di Supabase dulu.',
          );
        }
        return (ok: false, message: 'Gagal klaim dana: ${msg.replaceFirst('PostgrestException', '').trim()}');
      }
    }
    final batches = _cairkan(now: at, onlyUmkmId: umkmId);
    _claimTimerStart.remove(umkmId);
    if (batches.isEmpty) return (ok: false, message: 'Belum ada dana yang siap dicairkan.');
    return (
      ok: true,
      message: 'Dana ${formatRupiah(batches.first.amount)} langsung cair ke rekening percobaan.',
    );
  }

  /// Admin menyalakan / mematikan mode uji (klaim dana 1 menit).
  void adminSetPayoutTestMode(bool on) {
    state = state.copyWith(payoutSettings: state.payoutSettings.copyWith(testMode: on));
    _sync('Mode uji pencairan', (r) => r.setPayoutTestMode(on), refresh: false);
  }

  void adminMarkPayoutTransferred(String batchId, {String note = ''}) {
    final b = state.payoutBatches.where((x) => x.id == batchId).firstOrNull;
    if (b == null || b.isTransferred) return;
    final trimmedNote = note.trim();
    final nextBalances = Map<String, int>.from(state.walletBalances);
    if (!b.balanceAlreadyDeducted && nextBalances.containsKey(b.umkmId)) {
      nextBalances[b.umkmId] = max(0, nextBalances[b.umkmId]! - b.amount);
    }
    final nextTransferred = Map<String, int>.from(state.walletTransferredTotals);
    nextTransferred[b.umkmId] = state.walletTransferred(b.umkmId) + b.amount;
    final targetBankLabel = b.bankLabel.isNotEmpty ? b.bankLabel : state.bankAccountOf(b.umkmId).label;
    state = state.copyWith(
      walletBalances: nextBalances,
      walletTransferredTotals: nextTransferred,
      payoutBatches: [
        for (final x in state.payoutBatches)
          if (x.id == batchId)
            x.copyWith(
              status: PayoutBatchStatus.transferred,
              transferredAt: 'Baru saja',
              note: trimmedNote.isEmpty ? x.note : trimmedNote,
            )
          else
            x,
      ],
      notifications: [
        if (b.umkmId == state.myUmkmId)
          _notif(
            role: AppRole.umkm,
            title: 'Dana Ditransfer: ${formatRupiah(b.amount)}',
            preview: 'Pencairan ${b.id} sudah ditransfer ke rekening Anda.',
            body: 'Admin Shareasa telah mentransfer ${formatRupiah(b.amount)} ke rekening '
                '$targetBankLabel.${trimmedNote.isEmpty ? '' : ' Catatan: $trimmedNote'}',
            category: 'Pembayaran',
            target: '/umkm/wallet',
          ),
        ...state.notifications,
      ],
    );
    _sync('Tandai sudah ditransfer', (r) => r.markPayoutTransferred(batchId, note: trimmedNote));
  }

  void adminUpdatePayoutSettings(PayoutSettings s) {
    state = state.copyWith(payoutSettings: s);
    _sync('Pengaturan pencairan', (r) => r.updatePayoutSettings(s), refresh: false);
  }

  void setBankAccount(String umkmId, VendorBankAccount account) {
    state = state.copyWith(bankAccounts: {...state.bankAccounts, umkmId: account});
    _sync('Rekening pencairan', (r) => r.setBankAccount(umkmId, account), refresh: false);
  }

  /// Pemilik UMKM mengonfirmasi pencairan dana dari Saldo Rekening Shareasa ke rekening banknya.
  Future<({bool ok, String message, PayoutBatch? batch})> umkmWithdrawFunds(
    String umkmId, {
    int? amount,
    String note = '',
  }) async {
    final balance = state.walletBalance(umkmId);
    if (balance <= 0) {
      return (ok: false, message: 'Saldo rekening Shareasa Anda masih Rp 0.', batch: null);
    }
    final withdrawAmount = amount ?? balance;
    if (withdrawAmount <= 0) {
      return (ok: false, message: 'Nominal pencairan harus lebih dari Rp 0.', batch: null);
    }
    if (withdrawAmount > balance) {
      return (ok: false, message: 'Nominal pencairan melebihi saldo yang tersedia.', batch: null);
    }
    final minPayout = state.payoutSettings.minPayout;
    if (withdrawAmount < minPayout) {
      return (ok: false, message: 'Minimal pencairan adalah ${formatRupiah(minPayout)}.', batch: null);
    }
    final bank = state.bankAccountOf(umkmId);
    if (!bank.isComplete) {
      return (ok: false, message: 'Lengkapi rekening tujuan pencairan terlebih dahulu.', batch: null);
    }

    final repo = ref.read(supabaseRepositoryProvider);
    if (_syncer.enabled && repo != null) {
      try {
        final batch = await repo.umkmWithdrawFunds(amount: withdrawAmount, note: note);
        await _syncer.refresh();
        return (
          ok: true,
          message: 'Pengajuan pencairan ${formatRupiah(withdrawAmount)} diterima! Menunggu transfer Admin.',
          batch: batch,
        );
      } catch (e) {
        final raw = '$e'.replaceFirst('PostgrestException(message: ', '').split(', code:').first.trim();
        return (ok: false, message: 'Gagal mencairkan dana: $raw', batch: null);
      }
    }

    final now = DateTime.now();
    final date = _ymd(now);
    final unbatched = state.donations
        .where(
          (d) =>
              d.umkmId == umkmId &&
              d.status != DonationStatus.cancelled &&
              d.payoutId.isEmpty &&
              (d.creditedToWallet || d.isFullyPaymentConfirmed),
        )
        .toList();
    final splits = [for (final d in unbatched) state.splitOf(d)];
    final umkm = state.umkmById(umkmId);
    final batchId = 'PAY-${date.replaceAll('-', '')}-${_rand.nextInt(9000) + 1000}';
    final batch = PayoutBatch(
      id: batchId,
      umkmId: umkmId,
      umkmName: umkm?.name ?? 'UMKM',
      date: date,
      amount: withdrawAmount,
      orderIds: [for (final d in unbatched) d.id],
      commissionTotal: splits.fold(0, (t, x) => t + x.commission),
      platformTotal: splits.fold(0, (t, x) => t + x.platformShare),
      adminTaxTotal: splits.fold(0, (t, x) => t + x.adminTax),
      foodTaxTotal: splits.fold(0, (t, x) => t + x.foodTax),
      status: PayoutBatchStatus.pendingTransfer,
      transferredAt: '',
      note: note.trim().isEmpty ? 'Pengajuan pencairan dana oleh pemilik UMKM' : note.trim(),
      bankName: bank.bankName,
      accountNumber: bank.accountNumber,
      accountHolder: bank.accountHolder,
      balanceAlreadyDeducted: true,
    );
    final batchedCodes = {for (final d in unbatched) d.id};
    final nextBalance = max(0, balance - withdrawAmount);
    state = state.copyWith(
      walletBalances: {...state.walletBalances, umkmId: nextBalance},
      payoutBatches: [batch, ...state.payoutBatches],
      donations: [
        for (final d in state.donations)
          if (batchedCodes.contains(d.id)) d.copyWith(payoutId: batchId, paidOutAt: date) else d,
      ],
      notifications: [
        _notif(
          role: AppRole.umkm,
          title: 'Pengajuan Pencairan Diterima (Menunggu Transfer Admin)',
          preview: 'Pengajuan ${formatRupiah(withdrawAmount)} ke ${bank.bankName} (${bank.accountNumber}) menunggu transfer Admin.',
          body: 'Pengajuan pencairan $batchId sebesar ${formatRupiah(withdrawAmount)} ke ${bank.label} telah diterima dan menunggu transfer oleh Admin Shareasa.',
          category: 'Pembayaran',
          target: '/umkm/wallet',
        ),
        _notif(
          role: AppRole.admin,
          title: 'Pengajuan Pencairan UMKM ($batchId)',
          preview: '${umkm?.name ?? 'UMKM'} mengajukan pencairan ${formatRupiah(withdrawAmount)}.',
          body: '${umkm?.name ?? 'UMKM'} mengajukan pencairan $batchId sebesar ${formatRupiah(withdrawAmount)} ke ${bank.label}. Silakan transfer lalu tandai Sudah Ditransfer.',
          category: 'Pembayaran',
          target: '/admin/payouts',
        ),
        ...state.notifications,
      ],
    );
    return (
      ok: true,
      message: 'Pengajuan pencairan ${formatRupiah(withdrawAmount)} diterima! Menunggu transfer Admin.',
      batch: batch,
    );
  }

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
              image: (updated.avatarUrl != null && updated.avatarUrl!.trim().isNotEmpty)
                  ? updated.avatarUrl!.trim()
                  : (u.image.startsWith('assets/') ? u.image : DbMap.defaultFoodImage(updated.category)),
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
  /// Membuat donasi dari draf dengan metode QRIS dan verifikasi bukti bayar oleh Admin.
  /// [discountOverride]: diskon yang sudah dialokasikan oleh checkout keranjang
  /// (agar yang ditagih sama persis dengan yang ditampilkan).
  Donation confirmDonation({int? discountOverride}) {
    final d = state.donationDraft;
    final isDirect = d.mode == DonationMode.directFood;
    final food = isDirect ? null : state.foodById(d.foodId);
    final umkm = food == null ? null : state.umkmById(food.umkmId);
    if (!isDirect && !state.acceptsOrders(umkm)) throw StateError(AppData.notConnectedMessage);
    final donor = state.profileOf(AppRole.donor);
    final id = _txCode('DON');
    final subtotal = isDirect ? 0 : d.portions * (food?.pricePerPortion ?? 0);
    final courierOpt = CourierOption.byId(d.courierId);
    // Ongkir (per jarak & berat) dan biaya layanan sudah dihitung di form / keranjang.
    final shipping = isDirect ? 0 : d.shippingFee;
    final serviceFee = isDirect ? 0 : d.serviceFee;
    final voucher = isDirect ? null : state.voucherByCode(d.voucherCode);
    final charges = isDirect
        ? const OrderCharges(food: 0)
        : state.chargesFor(
            food: subtotal,
            shipping: shipping,
            adminFee: serviceFee,
            discount: discountOverride ?? voucher?.calculateDiscount(subtotal, shipping) ?? d.discountAmount,
          );
    final discount = charges.discount;
    final total = charges.total;
    final umkmName = isDirect ? 'Posko Shareasa ${AppData.cityLabel(donor.city)}'.trim() : (umkm?.name ?? '-');
    final foodName = isDirect ? d.customFoodName : (food?.name ?? '-');
    final target = SurabayaDirectory.recipientById(d.targetRecipientId);
    final resi = 'SHR-${courierOpt.codePrefix}-${DateTime.now().year.toString().substring(2)}-${id.substring(id.length - 4)}';
    final gatewayRef = 'QRIS-${id.replaceAll('-', '')}';
    final hasProof = !isDirect && d.paymentProofPath.isNotEmpty;
    final effectiveMethod = isDirect ? 'Donasi Langsung' : 'QRIS';
    final paymentStatus = isDirect
        ? 'tidak_perlu'
        : (hasProof ? 'menunggu_konfirmasi' : 'menunggu');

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
      paymentMethod: effectiveMethod,
      status: DonationStatus.pending,
      createdAt: 'Baru saja',
      scheduledDate: d.scheduledDate,
      note: d.note,
      customDietary: isDirect ? d.customDietary : '',
      customCookingTime: isDirect ? d.customCookingTime : '',
      customExpiryTime: isDirect ? d.customExpiryTime : '',
      customPickupAddress: isDirect ? d.customPickupAddress : '',
      isSimulated: false,
      targetRecipientId: target?.id ?? '',
      courier: courierOpt.name,
      shippingFee: shipping,
      serviceFee: serviceFee,
      distanceKm: d.distanceKm,
      foodTax: charges.foodTax,
      adminTax: charges.adminTax,
      trackingNumber: resi,
      deliveryAddress: d.deliveryAddress.isNotEmpty ? d.deliveryAddress : (target?.name ?? donor.address),
      voucherCode: voucher?.code ?? d.voucherCode,
      discountAmount: discount,
      currency: state.settings.currency,
      gatewayRef: gatewayRef,
      paymentProofUrl: hasProof ? d.paymentProofPath : '',
      paymentNote: hasProof ? d.paymentNote : '',
      paymentStatusDb: paymentStatus,
      paymentUploadedAt: hasProof ? 'Baru saja' : '',
      liveTracking: LiveTracking(
        courierName: '${courierOpt.name} (Resi $resi)',
        courierPhone: '0813-7745-2210',
        originLabel: isDirect ? 'Lokasi Donatur' : umkmName,
        // Ongkir dihitung ke lembaga tujuan bila dipilih, jadi tujuan pelacakan mengikuti itu.
        destinationLabel: target?.name ?? (d.deliveryAddress.isNotEmpty ? d.deliveryAddress : 'Posko Penyaluran Sekitar'),
        currentLocation: '${isDirect ? 'Lokasi Donatur' : umkmName} (Menunggu Konfirmasi)',
        coords: '-7.2819, 112.7949',
        eta: courierOpt.eta,
        progressStep: 0,
      ),
      timeline: [
        TimelineStep(
          key: 'pending',
          label: 'Donasi Diterima',
          desc: isDirect
              ? 'Jadwal penjemputan tercatat'
              : (hasProof
                  ? 'Bukti pembayaran $effectiveMethod diunggah · Menunggu konfirmasi Admin'
                  : 'Menunggu unggah bukti pembayaran $effectiveMethod · Resi $resi'),
          time: 'Baru saja',
          done: true,
          current: true,
        ),
        const TimelineStep(key: 'accepted', label: 'Dikonfirmasi UMKM', desc: 'Menunggu konfirmasi mitra'),
        TimelineStep(key: 'preparing', label: 'Sedang Disiapkan', desc: '${d.portions} porsi dimasak & dikemas'),
        TimelineStep(key: 'ready', label: 'Siap Disalurkan (${courierOpt.name})', desc: 'Resi $resi'),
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
      donationDraft: state.donationDraft.copyWith(paymentProofPath: '', paymentNote: ''),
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
                'Pesanan donasi $id telah tercatat via QRIS (${hasProof ? 'bukti diunggah, menunggu verifikasi Admin' : 'menunggu bukti bayar'}). Mohon perbarui status distribusi setelah pengemasan selesai.',
            category: 'Distribusi',
            target: '/umkm/distributions/$id/status',
          ),
        ...state.notifications,
      ],
    );
    // Donasi langsung (tanpa UMKM) belum punya alur di server — tetap lokal.
    if (!isDirect) _sync('Donasi', (r) => r.createFoodDonation(donation));
    trackEvent('order_completed', pagePath: '/donor/donate/confirm', productId: food?.id, orderValue: total);
    return donation;
  }

  /// Menyiapkan draf untuk "Donasi Lagi" / tombol donasi di detail makanan.
  void startSponsorDraft(String foodId, {int portions = 5}) =>
      updateDonationDraft((d) => d.copyWith(mode: DonationMode.umkmSponsor, foodId: foodId, portions: portions));

  // ---------------------------------------------------------------- Fidyah (DON-15)
  /// Warung makan yang boleh menerima amanah fidyah: hanya yang terhubung ke akun UMKM
  /// (agar pesanan & notifikasinya sampai), utamakan yang di kota donatur, lalu yang
  /// sedang online. Bila di kota donatur belum ada, semua warung yang terhubung.
  List<Umkm> fidyahUmkmCandidates() {
    final connected = state.umkms.where(state.acceptsOrders).toList();
    final city = AppData.cityKey(state.profileOf(AppRole.donor).city);
    final local = [for (final u in state.umkmsIn(state.profileOf(AppRole.donor).city)) if (state.acceptsOrders(u)) u];
    final pool = city.isEmpty || local.isEmpty ? connected : local;
    final online = pool.where((u) => u.isActiveNow).toList();
    return online.isEmpty ? pool : online;
  }

  /// Donatur memilih lembaga (panti/rusunawa) tujuan fidyah; warung makan
  /// penyalurnya lalu dipilih secara acak.
  void chooseFidyahRecipient(String recipientId) {
    final candidates = fidyahUmkmCandidates();
    final umkm = candidates.isEmpty ? null : candidates[_rand.nextInt(candidates.length)];
    updateFidyahDraft(
      (d) => d.copyWith(targetRecipientId: recipientId, umkmId: umkm?.id ?? d.umkmId),
    );
  }

  Donation confirmFidyah() {
    final f = state.fidyahDraft;
    // Warung harus terhubung ke akun UMKM agar amanah & notifikasinya sampai.
    var umkm = state.umkmById(f.umkmId);
    if (!state.acceptsOrders(umkm)) {
      final c = fidyahUmkmCandidates();
      if (c.isNotEmpty) umkm = c[_rand.nextInt(c.length)];
    }
    umkm ??= state.umkms.first;
    final total = fidyahTotal(f);
    final portions = fidyahPortions(total);
    final id = _txCode('FID');
    final target = SurabayaDirectory.recipientById(f.targetRecipientId);
    final hasProof = f.paymentProofPath.isNotEmpty;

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
      paymentMethod: 'QRIS',
      niat: f.niat,
      status: DonationStatus.accepted,
      createdAt: 'Baru saja',
      scheduledDate: 'Penyaluran dalam 24 jam',
      note: 'Konversi Fidyah ±$portions porsi makanan bergizi.',
      isSimulated: false,
      targetRecipientId: target?.id ?? '',
      paymentProofUrl: f.paymentProofPath,
      paymentNote: f.paymentNote,
      paymentStatusDb: hasProof ? 'menunggu_konfirmasi' : 'menunggu',
      paymentUploadedAt: hasProof ? 'Baru saja' : '',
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
          desc: hasProof
              ? 'QRIS · Bukti pembayaran menunggu konfirmasi Admin'
              : 'QRIS · Menunggu unggah bukti pembayaran',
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
      fidyahDraft: state.fidyahDraft.copyWith(paymentProofPath: '', paymentNote: ''),
      notifications: [
        _notif(
          role: AppRole.donor,
          title: 'Pembayaran Fidyah Tercatat',
          preview: 'Fidyah ${f.days} hari dialokasikan ke ${umkm.name}.',
          body:
              'Fidyah $id sebesar ${formatRupiah(total)} via QRIS telah dialokasikan ke ${umkm.name} untuk disalurkan menjadi ±$portions porsi makanan.',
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

  /// UMKM-10: selesaikan donasi + unggah bukti penyerahan (satu atau banyak foto).
  void completeDonationWithProof(
    String id, {
    required String photo,
    List<String> photos = const [],
    required String receivedBy,
    required String location,
    required String note,
  }) {
    final d = state.donationById(id);
    if (d == null) return;
    final seen = <String>{};
    final allPhotos = <String>[
      for (final p in (photos.isNotEmpty ? photos : [photo]))
        if (p.trim().isNotEmpty && seen.add(p.trim())) p.trim(),
    ];
    final primary = allPhotos.isNotEmpty ? allPhotos.first : photo;
    final photoWord = allPhotos.length > 1 ? '${allPhotos.length} foto bukti' : 'Foto bukti';
    _sync(
      'Bukti penyerahan',
      (r) => r.completeOrderWithProof(
        id,
        photo: primary,
        photos: allPhotos,
        receivedBy: receivedBy,
        location: location,
        note: note,
      ),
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
          photo: primary,
          photos: allPhotos,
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
                      '$photoWord penyerahan untuk ${d.id} telah kami unggah! Paket diterima oleh $receivedBy. Terima kasih atas kebaikannya Kak!',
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
          preview:
              '${d.umkmName} telah mengunggah ${allPhotos.length > 1 ? '${allPhotos.length} foto' : 'foto'} bukti selesai untuk ${d.id}.',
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
    final d = state.donationById(id);
    if (d == null) return;
    submitRating(
      txId: id,
      from: AppRole.donor,
      to: FeedbackParty(role: AppRole.umkm, name: d.umkmName, id: d.umkmId),
      stars: rating,
      review: review,
    );
  }

  // ---------------------------------------------------------------- Rating dua arah & laporan
  /// Nama tampilan akun peran [role] (nama toko untuk UMKM).
  String _displayName(AppRole role) {
    final p = state.profileOf(role);
    return role == AppRole.umkm && p.storeName.isNotEmpty ? p.storeName : p.name;
  }

  /// Beri / perbarui rating untuk pihak lain dalam transaksi yang sudah selesai.
  /// Berlaku dua arah: Donatur ↔ UMKM, UMKM ↔ Penerima, Penerima ↔ Donatur.
  TransactionRating submitRating({
    required String txId,
    required AppRole from,
    required FeedbackParty to,
    required int stars,
    String review = '',
    List<String> tags = const [],
  }) {
    final value = stars.clamp(1, 5);
    final text = review.trim();
    final existing = state.ratingFor(txId, from, to.role);
    final fromName = _displayName(from);
    final rating = TransactionRating(
      id: existing?.id ?? 'rat-${DateTime.now().microsecondsSinceEpoch}',
      txId: txId,
      fromRole: from,
      fromName: fromName,
      toRole: to.role,
      toName: to.name,
      toId: to.id,
      stars: value,
      review: text,
      tags: tags,
    );
    _sync('Penilaian', (r) => r.giveRating(txId, from, to.role, value, text, tags), refresh: false);

    final donorRatesUmkm = from == AppRole.donor && to.role == AppRole.umkm;
    state = state.copyWith(
      ratings: [rating, for (final r in state.ratings) if (r.id != rating.id) r],
      donations: donorRatesUmkm
          ? [
              for (final d in state.donations)
                if (d.id == txId && d.proof != null)
                  d.copyWith(proof: d.proof!.copyWith(rating: value, review: text))
                else
                  d,
            ]
          : null,
      notifications: existing != null
          ? null
          : [
              _notif(
                role: to.role,
                title: 'Anda Mendapat Rating $value★',
                preview: '${roleNoun(from)} $fromName menilai transaksi $txId.',
                body: '${roleNoun(from)} $fromName memberi Anda $value bintang untuk transaksi $txId.'
                    '${text.isEmpty ? '' : ' Ulasan: "$text"'}',
                category: 'Rating',
                target: '/feedback',
              ),
              ...state.notifications,
            ],
    );
    return rating;
  }

  /// Laporkan pihak lain dalam transaksi kepada Admin.
  UserReport submitReport({
    required String txId,
    required AppRole from,
    required FeedbackParty against,
    required String category,
    required String description,
  }) {
    final report = UserReport(
      id: _txCode('LAP'),
      txId: txId,
      reporterRole: from,
      reporterName: _displayName(from),
      reportedRole: against.role,
      reportedName: against.name,
      reportedId: against.id,
      category: category,
      description: description.trim(),
    );
    _sync('Laporan', (r) => r.submitReport(report));
    state = state.copyWith(
      reports: [report, ...state.reports],
      notifications: [
        _notif(
          role: from,
          title: 'Laporan Terkirim',
          preview: 'Laporan ${report.id} terhadap ${against.name} menunggu tinjauan Admin.',
          body: 'Terima kasih. Laporan ${report.id} ($category) terhadap ${roleNoun(against.role)} '
              '${against.name} pada transaksi $txId sudah diterima dan akan ditinjau Admin Shareasa. '
              'Identitas Anda tidak ditampilkan kepada pihak yang dilaporkan.',
          category: 'Laporan',
          target: '/feedback',
        ),
        _notif(
          role: AppRole.admin,
          title: 'Laporan Pengguna Baru',
          preview: '${roleNoun(from)} melaporkan ${roleNoun(against.role)} ${against.name}: $category',
          body: '${report.reporterName} (${roleNoun(from)}) melaporkan ${against.name} '
              '(${roleNoun(against.role)}) pada transaksi $txId.\n\nKategori: $category\n\n${report.description}',
          category: 'Laporan',
          target: '/admin/reports',
        ),
        ...state.notifications,
      ],
    );
    return report;
  }

  /// Admin menindaklanjuti laporan pengguna.
  void adminUpdateReport(String id, ReportStatus status, {String note = ''}) {
    final rep = AppData._firstWhere(state.reports, (r) => r.id == id);
    if (rep == null) return;
    _sync('Tindak laporan', (r) => r.adminUpdateReport(rep, status, note));
    state = state.copyWith(
      reports: [for (final r in state.reports) r.id == id ? r.copyWith(status: status, adminNote: note) : r],
      notifications: [
        _notif(
          role: rep.reporterRole,
          title: 'Laporan ${rep.id}: ${status.label}',
          preview: 'Laporan Anda terhadap ${rep.reportedName} ${status.label.toLowerCase()}.',
          body: 'Status laporan ${rep.id} terhadap ${rep.reportedName} kini "${status.label}".'
              '${note.isEmpty ? '' : '\n\nCatatan Admin: $note'}',
          category: 'Laporan',
          target: '/feedback',
        ),
        ...state.notifications,
      ],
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
      galleryImages: draft.galleryImages,
      weightGrams: draft.weightGrams,
    );
    state = state.copyWith(products: [product, ...state.products]);
    _sync('Produk baru', (r) => r.upsertProduct(product));
    return product;
  }

  void updateProduct(String id, FoodProduct Function(FoodProduct p) change, {bool sync = true}) {
    state = state.copyWith(products: [for (final p in state.products) p.id == id ? change(p) : p]);
    final updated = state.foodById(id);
    if (sync && updated != null) {
      final hasLocalPhoto =
          updated.image.isNotEmpty && !updated.image.startsWith('http') && !updated.image.startsWith('assets/');
      _sync('Produk', (r) => r.upsertProduct(updated), refresh: hasLocalPhoto);
    }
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

  // ---------------------------------------------------------------- Chat 3 Pihak & Langsung
  static ChatChannelType defaultChannelFor(String txId, AppRole viewer) {
    if (txId.startsWith('DM-')) return ChatChannelType.direct;
    if (txId.startsWith('REQ-')) {
      return viewer == AppRole.donor ? ChatChannelType.donorBeneficiary : ChatChannelType.umkmBeneficiary;
    }
    return viewer == AppRole.beneficiary ? ChatChannelType.donorBeneficiary : ChatChannelType.donorUmkm;
  }

  static List<ChatMessage> _sortMessages(List<ChatMessage> list) {
    final sorted = [...list];
    sorted.sort((a, b) {
      final ta = a.createdAt;
      final tb = b.createdAt;
      if (ta == null && tb == null) return 0;
      if (ta == null) return -1;
      if (tb == null) return 1;
      return ta.compareTo(tb);
    });
    return sorted;
  }

  void mergeRemoteChats(List<ChatThread> remoteChats) {
    final merged = <ChatThread>[];
    for (final rc in remoteChats) {
      final local = state.chatByRemoteId(rc.remoteChatId) ?? state.chatByTx(rc.txId, rc.channelType);
      if (local == null) {
        merged.add(rc);
      } else {
        final pendingOrFailed = local.messages.where((m) => m.status != MessageDeliveryStatus.sent).toList();
        final existingIds = {for (final m in rc.messages) m.id};
        final combined = _sortMessages([
          ...rc.messages,
          for (final m in pendingOrFailed)
            if (!existingIds.contains(m.id)) m,
        ]);
        merged.add(rc.copyWith(messages: combined));
      }
    }
    // Pertahankan thread lokal yang belum sempat tersimpan di server.
    for (final lc in state.chats) {
      final exists = merged.any(
        (m) =>
            (lc.remoteChatId != null && m.remoteChatId == lc.remoteChatId) ||
            (m.txId == lc.txId && m.channelType == lc.channelType),
      );
      if (!exists && lc.messages.any((m) => m.status != MessageDeliveryStatus.sent)) {
        merged.add(lc);
      }
    }
    state = state.copyWith(chats: merged);
  }

  ChatThread? getOrCreateChat(String txId, {ChatChannelType? channel, AppRole? viewer}) {
    final resolvedChannel = channel ?? defaultChannelFor(txId, viewer ?? AppRole.donor);
    final existing = state.chatByTx(txId, resolvedChannel);
    if (existing != null) return existing;

    final req = state.requestById(txId) ??
        (txId.startsWith('REQ-')
            ? null
            : state.requests.where((r) => r.orderCode == txId).firstOrNull);
    final d = state.donationById(txId) ??
        (req?.orderCode != null ? state.donationById(req!.orderCode!) : null);
    if (d == null && req == null) return null;

    final umkmId = d?.umkmId ?? req!.umkmId;
    final umkmName = d?.umkmName ?? req!.umkmName;
    final donorName = d?.donorName.isNotEmpty == true
        ? d!.donorName
        : (req?.donorName.isNotEmpty == true ? req!.donorName : 'Donatur');
    final beneficiaryName = req?.beneficiaryName.isNotEmpty == true
        ? req!.beneficiaryName
        : (d?.beneficiaryName ?? '');
    final umkm = state.umkmById(umkmId);
    final umkmAvatar = (d?.umkmAvatarUrl.isNotEmpty == true ? d!.umkmAvatarUrl : null) ??
        (req?.umkmAvatarUrl.isNotEmpty == true ? req!.umkmAvatarUrl : null) ??
        (umkm != null && umkm.image.startsWith('http') ? umkm.image : null);

    final chat = ChatThread(
      id: 'chat-$txId-${resolvedChannel.dbValue}',
      txId: txId,
      txType: d != null ? (d.isFidyah ? 'fidyah' : 'food') : 'request',
      channelType: resolvedChannel,
      umkmId: umkmId,
      umkmName: umkmName,
      donorName: donorName,
      beneficiaryName: beneficiaryName,
      donorAvatarUrl: d?.donorAvatarUrl.isNotEmpty == true
          ? d!.donorAvatarUrl
          : (req?.donorAvatarUrl.isNotEmpty == true ? req!.donorAvatarUrl : null),
      umkmAvatarUrl: umkmAvatar,
      beneficiaryAvatarUrl: req?.beneficiaryAvatarUrl.isNotEmpty == true
          ? req!.beneficiaryAvatarUrl
          : (d?.beneficiaryAvatarUrl.isNotEmpty == true ? d!.beneficiaryAvatarUrl : null),
      foodName: d?.foodName ?? req?.foodName,
      txStatus: d?.status.name ?? req?.status.name,
      requestId: req?.id,
      // Sapaan otomatis hanya untuk data contoh donatur<->umkm; akun asli mulai dari percakapan kosong.
      messages: [
        if (!_syncer.enabled && resolvedChannel == ChatChannelType.donorUmkm && d != null)
          ChatMessage(
            id: 'msg-init-${DateTime.now().millisecondsSinceEpoch}',
            senderRole: AppRole.umkm,
            senderName: d.umkmName,
            text:
                'Halo Kak ${d.donorName}, terima kasih atas transaksi $txId (${d.foodName}). Silakan chat di sini jika ada pesan khusus ya.',
            time: 'Baru saja',
            read: true,
            createdAt: DateTime.now(),
          ),
      ],
    );
    state = state.copyWith(chats: [chat, ...state.chats]);
    return chat;
  }

  /// Muat / buat percakapan langsung ke server Supabase dan perbarui state lokal.
  Future<ChatThread> ensureRemoteChat(String txId, ChatChannelType channel, AppRole viewer) async {
    final repo = ref.read(supabaseRepositoryProvider);
    if (!_syncer.enabled || repo == null) {
      return getOrCreateChat(txId, channel: channel, viewer: viewer)!;
    }
    final remote = await repo.ensureChatThread(txId, channel, viewer);
    _upsertSingleChat(remote);
    return remote;
  }

  /// Muat / buat percakapan langsung antar akun terdaftar (tanpa harus ada transaksi dulu).
  Future<ChatThread> ensureDirectChat({
    String? targetUserId,
    String? umkmId,
    required AppRole viewer,
  }) async {
    final repo = ref.read(supabaseRepositoryProvider);
    if (!_syncer.enabled || repo == null) {
      throw StateError('Chat langsung antar akun membutuhkan koneksi server Supabase.');
    }
    final remote = await repo.ensureDirectChat(
      targetUserId: targetUserId,
      umkmId: umkmId,
      viewerRole: viewer,
    );
    _upsertSingleChat(remote);
    return remote;
  }

  void _upsertSingleChat(ChatThread remote) {
    final existingIdx = state.chats.indexWhere(
      (c) =>
          (remote.remoteChatId != null && c.remoteChatId == remote.remoteChatId) ||
          (c.txId == remote.txId && c.channelType == remote.channelType),
    );
    if (existingIdx == -1) {
      state = state.copyWith(chats: [remote, ...state.chats]);
    } else {
      final local = state.chats[existingIdx];
      final pendingOrFailed = local.messages.where((m) => m.status != MessageDeliveryStatus.sent).toList();
      final existingIds = {for (final m in remote.messages) m.id};
      final combined = _sortMessages([
        ...remote.messages,
        for (final m in pendingOrFailed)
          if (!existingIds.contains(m.id)) m,
      ]);
      final updated = remote.copyWith(messages: combined);
      state = state.copyWith(chats: [
        for (var i = 0; i < state.chats.length; i++) i == existingIdx ? updated : state.chats[i],
      ]);
    }
  }

  void markChatRead(String txId, AppRole viewer, {ChatChannelType? channel}) {
    final chat = state.chatByTx(txId, channel);
    if (chat == null) return;
    if (chat.unreadFor(viewer) > 0) {
      final rid = chat.remoteChatId;
      if (rid != null && rid.isNotEmpty) {
        _sync('Chat', (r) => r.markChatReadById(rid), refresh: false);
      } else {
        _sync('Chat', (r) => r.markChatRead(txId), refresh: false);
      }
    }
    state = state.copyWith(
      chats: [
        for (final c in state.chats)
          if (c.id == chat.id)
            c.copyWith(
              unreadForDonor: viewer == AppRole.donor ? 0 : null,
              unreadForUmkm: viewer == AppRole.umkm ? 0 : null,
              unreadForBeneficiary: viewer == AppRole.beneficiary ? 0 : null,
              messages: [for (final m in c.messages) m.senderRole != viewer ? m.markRead() : m],
            )
          else
            c,
      ],
    );
  }

  void sendChatMessage(
    String txId,
    AppRole sender,
    String text, {
    bool autoReply = false,
    ChatChannelType channel = ChatChannelType.donorUmkm,
  }) {
    if (!autoReply) {
      final chat = state.chatByTx(txId, channel);
      _sync('Pesan chat', (r) async {
        await r.sendChatToThread(
          txCode: txId,
          channel: channel,
          viewerRole: sender,
          text: text,
          remoteChatId: chat?.remoteChatId,
        );
      }, refresh: false);
    }
    final now = DateTime.now();
    final time = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')} WIB';
    final target = state.chatByTx(txId, channel) ?? getOrCreateChat(txId, channel: channel, viewer: sender);
    if (target == null) return;
    state = state.copyWith(
      chats: [
        for (final c in state.chats)
          if (c.id == target.id)
            c.copyWith(
              lastMessageAt: now,
              messages: [
                ...c.messages,
                ChatMessage(
                  id: 'msg-${now.microsecondsSinceEpoch}',
                  senderRole: sender,
                  senderName: c.senderNameFor(sender),
                  text: text,
                  time: time,
                  read: autoReply,
                  createdAt: now,
                ),
              ],
              unreadForDonor:
                  c.involves(AppRole.donor) && sender != AppRole.donor && !autoReply ? c.unreadForDonor + 1 : null,
              unreadForUmkm:
                  c.involves(AppRole.umkm) && sender != AppRole.umkm && !autoReply ? c.unreadForUmkm + 1 : null,
              unreadForBeneficiary:
                  c.involves(AppRole.beneficiary) && sender != AppRole.beneficiary && !autoReply
                      ? c.unreadForBeneficiary + 1
                      : null,
            )
          else
            c,
      ],
    );
  }

  /// Kirim pesan dengan pelacakan status `sending` → `sent` / `failed` agar UI
  /// bisa menampilkan indikator gagal & tombol coba ulang (retry).
  Future<String?> sendChatMessageAsync({
    required String txId,
    required ChatChannelType channel,
    required AppRole sender,
    required String text,
    String? retryMessageId,
  }) async {
    final target = state.chatByTx(txId, channel) ?? getOrCreateChat(txId, channel: channel, viewer: sender);
    if (target == null) return 'Percakapan tidak ditemukan.';

    final now = DateTime.now();
    final time = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')} WIB';
    final tempId = retryMessageId ?? 'local-${now.microsecondsSinceEpoch}';
    final isRemote = _syncer.enabled;

    final optimistic = ChatMessage(
      id: tempId,
      senderRole: sender,
      senderName: target.senderNameFor(sender),
      text: text,
      time: time,
      read: false,
      createdAt: now,
      status: isRemote ? MessageDeliveryStatus.sending : MessageDeliveryStatus.sent,
      chatId: target.remoteChatId,
    );

    _replaceOrAppendMessage(target.id, tempId, optimistic);

    if (!isRemote) return null;

    final repo = ref.read(supabaseRepositoryProvider);
    if (repo == null) {
      _replaceOrAppendMessage(target.id, tempId, optimistic.copyWith(status: MessageDeliveryStatus.failed));
      return 'Koneksi ke server belum tersedia.';
    }

    try {
      final result = await repo.sendChatToThread(
        txCode: txId,
        channel: channel,
        viewerRole: sender,
        text: text,
        remoteChatId: target.remoteChatId,
        existingThread: target,
      );
      _upsertSentMessage(target.id, tempId, result.thread, result.message);
      return null;
    } catch (e) {
      _replaceOrAppendMessage(target.id, tempId, optimistic.copyWith(status: MessageDeliveryStatus.failed));
      return 'Pesan gagal dikirim. Ketuk untuk mencoba lagi.';
    }
  }

  void _replaceOrAppendMessage(String threadId, String tempId, ChatMessage replacement) {
    state = state.copyWith(
      chats: [
        for (final c in state.chats)
          if (c.id == threadId)
            c.copyWith(
              lastMessageAt: replacement.createdAt ?? c.lastMessageAt,
              messages: _sortMessages([
                if (c.messages.any((m) => m.id == tempId))
                  for (final m in c.messages) m.id == tempId ? replacement : m
                else ...[...c.messages, replacement],
              ]),
            )
          else
            c,
      ],
    );
  }

  void _upsertSentMessage(String localThreadId, String tempId, ChatThread remoteThread, ChatMessage saved) {
    state = state.copyWith(
      chats: [
        for (final c in state.chats)
          if (c.id == localThreadId || (remoteThread.remoteChatId != null && c.remoteChatId == remoteThread.remoteChatId))
            c.copyWith(
              id: remoteThread.id,
              remoteChatId: remoteThread.remoteChatId,
              lastMessageAt: saved.createdAt ?? c.lastMessageAt,
              messages: _sortMessages([
                for (final m in c.messages)
                  if (m.id != tempId && m.id != saved.id) m,
                saved.copyWith(status: MessageDeliveryStatus.sent),
              ]),
            )
          else
            c,
      ],
    );
  }

  /// Tangani pesan masuk dari Supabase Realtime. Mengembalikan `true` jika thread ditemukan
  /// secara lokal; `false` jika caller perlu memuat daftar chat baru dari server.
  bool handleRealtimeMessage(
    Map<String, dynamic> row, {
    required String currentUid,
    required AppRole currentRole,
    String? activeRemoteChatId,
  }) {
    final chatId = row['chat_id'] as String?;
    final thread = state.chatByRemoteId(chatId);
    if (thread == null) return false;

    final senderId = row['pengirim_id'] as String?;
    final incoming = DbMap.chatMessage(
      row,
      donorName: thread.donorName,
      umkmName: thread.umkmName,
      beneficiaryName: thread.beneficiaryName.isEmpty ? 'Penerima Manfaat' : thread.beneficiaryName,
    );

    final alreadyExists = thread.messages.any((m) => m.id == incoming.id);
    if (alreadyExists) return true;

    // Jika ini pantulan dari pesan kita sendiri yang baru saja dikirim secara optimistic, ganti pesan temp-nya.
    final filtered = <ChatMessage>[];
    var matchedOptimistic = false;
    for (final m in thread.messages) {
      if (!matchedOptimistic &&
          senderId == currentUid &&
          m.status == MessageDeliveryStatus.sending &&
          m.text == incoming.text) {
        matchedOptimistic = true;
        continue;
      }
      filtered.add(m);
    }

    final isFromOther = senderId != null && senderId != currentUid;
    final isViewing = activeRemoteChatId != null && activeRemoteChatId == thread.remoteChatId;

    state = state.copyWith(
      chats: [
        for (final c in state.chats)
          if (c.id == thread.id)
            c.copyWith(
              lastMessageAt: incoming.createdAt ?? c.lastMessageAt,
              messages: _sortMessages([...filtered, incoming]),
              unreadForDonor: isFromOther && !isViewing && currentRole == AppRole.donor ? c.unreadForDonor + 1 : null,
              unreadForUmkm: isFromOther && !isViewing && currentRole == AppRole.umkm ? c.unreadForUmkm + 1 : null,
              unreadForBeneficiary:
                  isFromOther && !isViewing && currentRole == AppRole.beneficiary ? c.unreadForBeneficiary + 1 : null,
            )
          else
            c,
      ],
    );
    return true;
  }

  void handleRealtimeMessageUpdate(Map<String, dynamic> row) {
    final id = row['id'] as String?;
    final chatId = row['chat_id'] as String?;
    final read = row['dibaca'] == true;
    if (id == null) return;
    state = state.copyWith(
      chats: [
        for (final c in state.chats)
          if (chatId == null || c.remoteChatId == chatId || c.id == chatId)
            c.copyWith(
              messages: [
                for (final m in c.messages) m.id == id ? m.copyWith(read: read) : m,
              ],
            )
          else
            c,
      ],
    );
  }

  // ---------------------------------------------------------------- Keranjang, Wishlist, Ulasan, Retur, Komunitas
  /// Menambah ke keranjang. `false` bila warungnya belum bisa menerima pesanan.
  bool addToCart(String productId, {int portions = 1}) {
    if (!state.foodAcceptsOrders(productId)) return false;
    final existing = state.cart.where((c) => c.productId == productId).firstOrNull;
    final updated = existing == null
        ? [...state.cart, CartItem(productId: productId, portions: portions.clamp(1, 100))]
        : [
            for (final c in state.cart)
              c.productId == productId ? c.copyWith(portions: (c.portions + portions).clamp(1, 100)) : c,
          ];
    state = state.copyWith(cart: updated);
    trackEvent('add_to_cart', pagePath: '/donor/cart', productId: productId);
    return true;
  }

  void updateCartQty(String productId, int portions) {
    if (portions <= 0) {
      removeFromCart(productId);
      return;
    }
    state = state.copyWith(
      cart: [
        for (final c in state.cart)
          if (c.productId == productId) c.copyWith(portions: portions.clamp(1, 100)) else c,
      ],
    );
  }

  void removeFromCart(String productId) {
    state = state.copyWith(cart: state.cart.where((c) => c.productId != productId).toList());
  }

  void clearCart() => state = state.copyWith(cart: const []);

  /// Checkout seluruh keranjang sekaligus dengan alamat, kurir, voucher, dan metode bayar.
  List<Donation> checkoutCart({
    required String deliveryAddress,
    required String courierId,
    String paymentMethod = 'QRIS',
    required String scheduledDate,
    String voucherCode = '',
    String targetRecipientId = '',
    String note = '',
    String paymentProofPath = '',
    String paymentNote = '',
  }) {
    if (state.cart.isEmpty) return const [];
    // Satu toko = satu pesanan: ongkir (jarak & berat) + biaya layanan per toko.
    final groups = state.shipmentsFor(state.cart, courierId: courierId, targetRecipientId: targetRecipientId);
    if (groups.isEmpty || groups.any((g) => !g.ready)) return const [];
    final created = <Donation>[];
    final subtotalAll = groups.fold<int>(0, (s, g) => s + g.subtotal);
    final shippingAll = groups.fold<int>(0, (s, g) => s + g.shippingFee);
    final voucher = state.voucherByCode(voucherCode);
    final totalDiscount = voucher?.calculateDiscount(subtotalAll, shippingAll) ?? 0;
    // Diskon dialokasikan berurutan ke pesanan (sama persis dengan rincian di keranjang).
    final lines = state.cartCharges(groups, discount: totalDiscount);
    var lineIndex = 0;
    var voucherUsed = false;

    for (final g in groups) {
      var firstInGroup = true;
      for (final item in g.items) {
        final food = state.foodById(item.productId);
        if (food == null) continue;
        final lineDiscount = lines[lineIndex++].discount;
        // Kode voucher dicatat sekali (kuota terpakai satu kali per checkout).
        final carriesVoucher = !voucherUsed && lineDiscount > 0;
        if (carriesVoucher) voucherUsed = true;
        state = state.copyWith(
          donationDraft: state.donationDraft.copyWith(
            mode: DonationMode.umkmSponsor,
            foodId: food.id,
            portions: item.portions,
            deliveryAddress: deliveryAddress,
            courierId: courierId,
            // Ongkir & biaya layanan toko ini ditagihkan sekali, di item pertamanya.
            shippingFee: firstInGroup ? g.shippingFee : 0,
            serviceFee: firstInGroup ? g.serviceFee : 0,
            distanceKm: g.quote?.distanceKm,
            voucherCode: carriesVoucher ? (voucher?.code ?? '') : '',
            discountAmount: lineDiscount,
            paymentMethod: 'QRIS',
            scheduledDate: scheduledDate,
            targetRecipientId: targetRecipientId,
            note: note,
            paymentProofPath: paymentProofPath,
            paymentNote: paymentNote,
          ),
        );
        created.add(confirmDonation(discountOverride: lineDiscount));
        firstInGroup = false;
      }
    }
    clearCart();
    return created;
  }

  void toggleWishlist(String productId) {
    final exists = state.wishlistIds.contains(productId);
    final next = {...state.wishlistIds};
    if (exists) {
      next.remove(productId);
    } else {
      next.add(productId);
    }
    state = state.copyWith(wishlistIds: next);
    _sync('Wishlist', (r) => r.toggleWishlist(productId, !exists), refresh: false);
  }

  void setCurrency(String currency) => updateSettings((s) => s.copyWith(currency: currency));

  void addReview({
    required String productId,
    required String umkmId,
    required int rating,
    required String comment,
    required AppRole authorRole,
  }) {
    final prof = state.profileOf(authorRole);
    final review = ProductReview(
      id: 'rev-${DateTime.now().microsecondsSinceEpoch}',
      productId: productId,
      umkmId: umkmId,
      userId: prof.id,
      authorName: prof.name.isEmpty ? 'Pengguna Shareasa' : prof.name,
      rating: rating.clamp(1, 5),
      comment: comment.trim(),
      createdAt: 'Baru saja',
    );
    state = state.copyWith(reviews: [review, ...state.reviews]);
    _sync('Ulasan produk', (r) => r.submitReview(review), refresh: false);
  }

  ReturnRequest submitReturnRequest({
    required String orderCode,
    required String reason,
    required String detail,
    required String requestedSolution,
    required AppRole authorRole,
  }) {
    final prof = state.profileOf(authorRole);
    final req = ReturnRequest(
      id: 'ret-${DateTime.now().microsecondsSinceEpoch}',
      code: _txCode('RET'),
      orderCode: orderCode,
      userId: prof.id,
      requesterName: prof.name.isEmpty ? 'Pengguna Shareasa' : prof.name,
      reason: reason,
      detail: detail.trim(),
      requestedSolution: requestedSolution,
      status: 'diajukan',
      createdAt: 'Baru saja',
    );
    state = state.copyWith(returnRequests: [req, ...state.returnRequests]);
    _sync('Pengajuan retur', (r) => r.submitReturnRequest(req), refresh: false);
    return req;
  }

  void addCommunityPost({
    required String title,
    required String body,
    required String tag,
    required AppRole authorRole,
  }) {
    final prof = state.profileOf(authorRole);
    final post = CommunityPost(
      id: 'post-${DateTime.now().microsecondsSinceEpoch}',
      userId: prof.id,
      authorName: authorRole == AppRole.umkm && prof.storeName.isNotEmpty ? prof.storeName : prof.name,
      authorRole: authorRole,
      title: title.trim(),
      body: body.trim(),
      tag: tag,
      likesCount: 0,
      createdAt: 'Baru saja',
    );
    state = state.copyWith(communityPosts: [post, ...state.communityPosts]);
    _sync('Postingan komunitas', (r) => r.createCommunityPost(post), refresh: false);
  }

  void toggleLikePost(String postId) {
    state = state.copyWith(
      communityPosts: [
        for (final p in state.communityPosts)
          if (p.id == postId)
            p.copyWith(
              likedByMe: !p.likedByMe,
              likesCount: max(0, p.likesCount + (p.likedByMe ? -1 : 1)),
            )
          else
            p,
      ],
    );
    final liked = state.communityPosts.where((p) => p.id == postId).firstOrNull?.likedByMe ?? false;
    if (liked) {
      _sync('Suka komunitas', (r) => r.likeCommunityPost(postId), refresh: false);
    }
  }

  void trackEvent(
    String eventType, {
    String pagePath = '',
    String? productId,
    int orderValue = 0,
  }) {
    final nextCounts = Map<String, int>.from(state.localEventCounts);
    nextCounts[eventType] = (nextCounts[eventType] ?? 0) + 1;
    state = state.copyWith(localEventCounts: nextCounts);
    final repo = ref.read(supabaseRepositoryProvider);
    if (repo != null && _syncer.enabled) {
      repo.logAnalyticsEvent(
        eventType,
        pagePath: pagePath,
        productId: productId,
        orderValue: orderValue,
      );
    }
  }

  // ---------------------------------------------------------------- Panel Admin
  FoodProduct adminAddProduct(FoodProduct draft) {
    final id = SupabaseRepository.newUuid();
    final product = draft.copyWith(
      dailyQuota: max(10, draft.dailyQuota > 0 ? draft.dailyQuota : draft.stockAvailable),
      targetPortions: max(10, draft.targetPortions > 0 ? draft.targetPortions : draft.stockAvailable),
    );
    final created = FoodProduct(
      id: id,
      umkmId: product.umkmId,
      name: product.name,
      category: product.category,
      dietary: product.dietary,
      pricePerPortion: product.pricePerPortion,
      stockAvailable: product.stockAvailable,
      dailyQuota: product.dailyQuota,
      targetPortions: product.targetPortions,
      isAvailable: product.isAvailable,
      cookingTime: product.cookingTime,
      expiryTime: product.expiryTime,
      pickupWindow: product.pickupWindow,
      description: product.description,
      image: product.image,
      galleryImages: product.galleryImages,
      videoUrl: product.videoUrl,
      specs: product.specs,
    );
    state = state.copyWith(products: [created, ...state.products]);
    _sync('Admin tambah produk', (r) => r.upsertProduct(created));
    return created;
  }

  void adminUpdateProduct(FoodProduct updated) {
    state = state.copyWith(
      products: [for (final p in state.products) p.id == updated.id ? updated : p],
    );
    _sync('Admin ubah produk', (r) => r.upsertProduct(updated));
  }

  void adminDeleteProduct(String id) {
    state = state.copyWith(products: state.products.where((p) => p.id != id).toList());
    _sync('Admin hapus produk', (r) => r.deleteProduct(id));
  }

  void adminUpdateOrderLogistics(
    String orderCode, {
    required DonationStatus status,
    String? courier,
    String? trackingNumber,
  }) {
    setDonationStatus(orderCode, status, sync: false);
    _updateDonation(
      orderCode,
      (d) => d.copyWith(
        courier: (courier != null && courier.isNotEmpty) ? courier : d.courier,
        trackingNumber: (trackingNumber != null && trackingNumber.isNotEmpty) ? trackingNumber : d.trackingNumber,
      ),
    );
    _sync(
      'Admin update logistik',
      (r) => r.adminUpdateOrderLogistics(orderCode, status: status, courier: courier, trackingNumber: trackingNumber),
    );
  }

  /// Donatur mengunggah / mengirim ulang bukti pembayaran untuk ACC Admin & Pemilik UMKM.
  void submitPaymentProof(
    String orderCode, {
    required String proofPath,
    String note = '',
  }) {
    final trimmedNote = note.trim();
    _updateDonation(
      orderCode,
      (d) => d.copyWith(
        paymentProofUrl: proofPath,
        paymentNote: trimmedNote.isEmpty ? d.paymentNote : trimmedNote,
        paymentStatusDb: 'menunggu_konfirmasi',
        paymentUploadedAt: 'Baru saja',
        paymentRejectionReason: '',
        adminPaymentApproval: PaymentPartyApproval.pending,
        umkmPaymentApproval: PaymentPartyApproval.pending,
        adminPaymentRejectionReason: '',
        umkmPaymentRejectionReason: '',
      ),
    );
    _sync(
      'Kirim bukti pembayaran',
      (r) => r.submitPaymentProof(orderCode, proofSource: proofPath, note: trimmedNote),
    );
  }

  /// Admin mengonfirmasi atau menolak bukti pembayaran (independen dari UMKM).
  void adminConfirmPayment(
    String orderCode, {
    required bool approved,
    String reason = '',
  }) =>
      _confirmPayment(orderCode, approved: approved, reason: reason, byUmkm: false);

  /// Warung makan (UMKM) penerima pesanan ikut memverifikasi apakah dana sudah masuk
  /// tanpa harus menunggu Admin terlebih dahulu. Mengembalikan `false` bila bukan pesanan tokonya.
  bool umkmConfirmPayment(
    String orderCode, {
    required bool approved,
    String reason = '',
  }) {
    final d = state.donationById(orderCode);
    if (d == null || d.umkmId != state.myUmkmId) return false;
    _confirmPayment(orderCode, approved: approved, reason: reason, byUmkm: true);
    return true;
  }

  void _confirmPayment(
    String orderCode, {
    required bool approved,
    required String reason,
    required bool byUmkm,
  }) {
    final existing = state.donationById(orderCode);
    if (existing == null) return;
    final cleanReason = reason.trim().isEmpty
        ? (byUmkm
            ? 'Dana belum masuk ke warung. Silakan cek & unggah ulang bukti.'
            : 'Bukti pembayaran tidak valid atau buram. Silakan unggah ulang.')
        : reason.trim();

    if (approved) {
      final nextAdmin = byUmkm ? existing.adminPaymentApproval : PaymentPartyApproval.approved;
      final nextUmkm = byUmkm ? PaymentPartyApproval.approved : existing.umkmPaymentApproval;
      final bothApproved =
          nextAdmin == PaymentPartyApproval.approved && nextUmkm == PaymentPartyApproval.approved;

      if (bothApproved) {
        if (existing.status == DonationStatus.pending) {
          setDonationStatus(orderCode, DonationStatus.accepted, sync: false);
        }
        final share = existing.vendorShareAmount ?? state.splitOf(existing).vendorShare;
        final shouldCredit = !existing.creditedToWallet && existing.umkmId.isNotEmpty && share > 0;
        _updateDonation(
          orderCode,
          (d) => d.copyWith(
            paymentStatusDb: 'lunas',
            paymentConfirmedAt: 'Baru saja',
            paymentRejectionReason: '',
            adminPaymentApproval: nextAdmin,
            umkmPaymentApproval: nextUmkm,
            adminPaymentRejectionReason: byUmkm ? d.adminPaymentRejectionReason : '',
            umkmPaymentRejectionReason: byUmkm ? '' : d.umkmPaymentRejectionReason,
            creditedToWallet: true,
            vendorShareAmount: d.vendorShareAmount ?? share,
          ),
        );
        if (shouldCredit) {
          final currentBal = state.walletBalance(existing.umkmId);
          state = state.copyWith(
            walletBalances: {...state.walletBalances, existing.umkmId: currentBal + share},
            notifications: [
              _notif(
                role: AppRole.umkm,
                title: 'Pembayaran Lunas & Saldo Masuk Dompet (${existing.id})',
                preview: '${formatRupiah(share)} masuk ke Saldo Rekening Shareasa Anda.',
                body: 'Transaksi ${existing.id} telah disetujui Admin & UMKM. '
                    'Dana bagian Anda otomatis masuk dompet dan siap dicairkan.',
                category: 'Pembayaran',
                target: '/umkm/wallet',
              ),
              ...state.notifications,
            ],
          );
        }
      } else {
        final otherRejected = byUmkm
            ? nextAdmin == PaymentPartyApproval.rejected
            : nextUmkm == PaymentPartyApproval.rejected;
        final otherReason = byUmkm ? existing.adminPaymentRejectionReason : existing.umkmPaymentRejectionReason;
        _updateDonation(
          orderCode,
          (d) => d.copyWith(
            paymentStatusDb: otherRejected ? 'gagal' : 'menunggu_konfirmasi',
            paymentConfirmedAt: 'Baru saja',
            paymentRejectionReason: otherRejected ? otherReason : '',
            adminPaymentApproval: nextAdmin,
            umkmPaymentApproval: nextUmkm,
            adminPaymentRejectionReason: byUmkm ? d.adminPaymentRejectionReason : '',
            umkmPaymentRejectionReason: byUmkm ? '' : d.umkmPaymentRejectionReason,
          ),
        );
      }
    } else {
      _updateDonation(
        orderCode,
        (d) => d.copyWith(
          paymentStatusDb: 'gagal',
          paymentConfirmedAt: 'Baru saja',
          paymentRejectionReason: cleanReason,
          adminPaymentApproval: byUmkm ? d.adminPaymentApproval : PaymentPartyApproval.rejected,
          umkmPaymentApproval: byUmkm ? PaymentPartyApproval.rejected : d.umkmPaymentApproval,
          adminPaymentRejectionReason: byUmkm ? d.adminPaymentRejectionReason : cleanReason,
          umkmPaymentRejectionReason: byUmkm ? cleanReason : d.umkmPaymentRejectionReason,
        ),
      );
    }
    _sync(
      approved ? 'Konfirmasi pembayaran' : 'Tolak bukti pembayaran',
      (r) => byUmkm
          ? r.umkmConfirmPayment(orderCode, approved: approved, reason: cleanReason)
          : r.adminConfirmPayment(orderCode, approved: approved, reason: cleanReason),
    );
  }

  void adminUpsertVoucher(Voucher v, {bool isNew = false}) {
    final voucher = isNew
        ? Voucher(
            id: SupabaseRepository.newUuid(),
            code: v.code.trim().toUpperCase(),
            title: v.title.trim(),
            description: v.description.trim(),
            discountType: v.discountType,
            value: v.value,
            maxDiscount: v.maxDiscount,
            minOrder: v.minOrder,
            quota: v.quota,
            usedCount: v.usedCount,
            active: v.active,
            expiresAt: v.expiresAt,
          )
        : v;
    final exists = state.vouchers.any((x) => x.id == voucher.id);
    state = state.copyWith(
      vouchers: exists
          ? [for (final x in state.vouchers) x.id == voucher.id ? voucher : x]
          : [voucher, ...state.vouchers],
    );
    _sync('Admin simpan voucher', (r) => r.adminUpsertVoucher(voucher));
  }

  void adminDeleteVoucher(String id) {
    state = state.copyWith(vouchers: state.vouchers.where((v) => v.id != id).toList());
    _sync('Admin hapus voucher', (r) => r.adminDeleteVoucher(id));
  }

  void adminUpdateReturnStatus(String id, String status, String adminNote) {
    state = state.copyWith(
      returnRequests: [
        for (final r in state.returnRequests) r.id == id ? r.copyWith(status: status, adminNote: adminNote) : r,
      ],
    );
    _sync('Admin update retur', (r) => r.adminUpdateReturnStatus(id, status, adminNote));
  }

  void adminToggleUmkmVerified(String umkmId) {
    final target = state.umkmById(umkmId);
    if (target == null) return;
    final next = !target.verified;
    state = state.copyWith(
      umkms: [for (final u in state.umkms) u.id == umkmId ? u.copyWith(verified: next) : u],
    );
    _sync('Verifikasi UMKM', (r) => r.adminToggleUmkmVerified(umkmId, next));
  }

  void adminToggleUserVerified(String userId) {
    final target = state.adminUsers.where((u) => u.id == userId).firstOrNull;
    if (target == null) return;
    final next = !target.verified;
    state = state.copyWith(
      adminUsers: [for (final u in state.adminUsers) u.id == userId ? u.copyWith(verified: next) : u],
    );
    _sync('Verifikasi pengguna', (r) => r.adminToggleUserVerified(userId, next));
  }

  void adminDeleteReview(String id) {
    state = state.copyWith(reviews: state.reviews.where((r) => r.id != id).toList());
    _sync('Hapus ulasan', (r) => r.adminDeleteReview(id));
  }

  void adminDeleteCommunityPost(String id) {
    state = state.copyWith(communityPosts: state.communityPosts.where((p) => p.id != id).toList());
    _sync('Hapus postingan', (r) => r.adminDeleteCommunityPost(id));
  }
}
