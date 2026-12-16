import '../../shared/models/donation.dart';

/// Aturan pencairan dana harian ke dompet vendor UMKM.
///
/// Semua pembayaran QRIS masuk ke rekening Admin (Shareasa). Setiap hari pada
/// [payoutHour]:[payoutMinute] WIB, bagian vendor dari pesanan yang memenuhi syarat
/// dipindahkan ke saldo dompet vendor; Admin lalu mentransfer manual & menandainya.
/// Semua angka di sini dapat diubah Admin (tabel `pengaturan_pencairan`).
class PayoutSettings {
  const PayoutSettings({
    this.commissionPercent = 10,
    this.fidyahCommissionPercent = 10,
    this.payoutHour = 23,
    this.payoutMinute = 59,
    this.requireCompleted = true,
    this.minPayout = 0,
    this.gosendShippingToVendor = false,
    this.vendorShippingToVendor = true,
    this.enabled = true,
  });

  /// Komisi Shareasa (%) dari harga makanan pesanan sponsor.
  final double commissionPercent;

  /// Komisi Shareasa (%) dari nilai fidyah.
  final double fidyahCommissionPercent;

  /// Jam & menit pencairan harian (WIB).
  final int payoutHour;
  final int payoutMinute;

  /// `true`: hanya pesanan Lunas **dan** sudah selesai disalurkan yang dicairkan.
  /// `false`: cukup Lunas.
  final bool requireCompleted;

  /// Saldo minimum per vendor agar ikut dibuatkan transfer malam itu (0 = selalu).
  final int minPayout;

  /// Ongkir pesanan GoSend diteruskan ke vendor? (default: tetap di Admin, Admin bayar driver).
  final bool gosendShippingToVendor;

  /// Ongkir pesanan "Diantar Vendor" diteruskan ke vendor? (default: ya).
  final bool vendorShippingToVendor;

  /// Pencairan otomatis aktif.
  final bool enabled;

  String get timeLabel =>
      '${payoutHour.toString().padLeft(2, '0')}:${payoutMinute.toString().padLeft(2, '0')}';

  PayoutSettings copyWith({
    double? commissionPercent,
    double? fidyahCommissionPercent,
    int? payoutHour,
    int? payoutMinute,
    bool? requireCompleted,
    int? minPayout,
    bool? gosendShippingToVendor,
    bool? vendorShippingToVendor,
    bool? enabled,
  }) =>
      PayoutSettings(
        commissionPercent: commissionPercent ?? this.commissionPercent,
        fidyahCommissionPercent: fidyahCommissionPercent ?? this.fidyahCommissionPercent,
        payoutHour: payoutHour ?? this.payoutHour,
        payoutMinute: payoutMinute ?? this.payoutMinute,
        requireCompleted: requireCompleted ?? this.requireCompleted,
        minPayout: minPayout ?? this.minPayout,
        gosendShippingToVendor: gosendShippingToVendor ?? this.gosendShippingToVendor,
        vendorShippingToVendor: vendorShippingToVendor ?? this.vendorShippingToVendor,
        enabled: enabled ?? this.enabled,
      );

  /// Waktu pencairan berikutnya setelah [now] (waktu lokal perangkat).
  DateTime nextRunAfter(DateTime now) {
    var at = DateTime(now.year, now.month, now.day, payoutHour, payoutMinute);
    if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
    return at;
  }
}

/// Rincian pembagian uang satu pesanan antara vendor & Shareasa.
class RevenueSplit {
  const RevenueSplit({
    required this.total,
    required this.foodSubtotal,
    required this.commissionPercent,
    required this.commission,
    required this.shipping,
    required this.shippingToVendor,
    required this.serviceFee,
    required this.discount,
  });

  /// Total yang dibayar donatur (masuk rekening Admin).
  final int total;

  /// Nilai makanan / fidyah (sebelum diskon, tanpa ongkir & biaya layanan).
  final int foodSubtotal;
  final double commissionPercent;

  /// Komisi Shareasa dari [foodSubtotal].
  final int commission;
  final int shipping;

  /// Ongkir yang menjadi hak vendor.
  final int shippingToVendor;
  final int serviceFee;

  /// Diskon voucher (voucher dibuat Admin, jadi ditanggung Shareasa).
  final int discount;

  /// Yang masuk ke dompet vendor.
  int get vendorShare => foodSubtotal - commission + shippingToVendor;

  /// Pendapatan bersih Shareasa.
  int get platformShare => total - vendorShare;

  /// Ongkir yang tetap di Admin (mis. untuk membayar driver GoSend).
  int get shippingKeptByAdmin => shipping - shippingToVendor;
}

abstract final class Payout {
  static bool isVendorDelivery(Donation d) => d.courier.toLowerCase().contains('vendor');

  static RevenueSplit split(Donation d, PayoutSettings s) {
    final shipping = d.shippingFee < 0 ? 0 : d.shippingFee;
    final service = d.serviceFee < 0 ? 0 : d.serviceFee;
    final discount = d.discountAmount < 0 ? 0 : d.discountAmount;
    // Nilai makanan = total - ongkir - biaya layanan + diskon (berlaku untuk sponsor & fidyah).
    final food = (d.totalAmount - shipping - service + discount).clamp(0, 1 << 40);
    final pct = d.isFidyah ? s.fidyahCommissionPercent : s.commissionPercent;
    final commission = (food * pct / 100).round().clamp(0, food);
    final toVendor = isVendorDelivery(d)
        ? (s.vendorShippingToVendor ? shipping : 0)
        : (s.gosendShippingToVendor ? shipping : 0);
    return RevenueSplit(
      total: d.totalAmount,
      foodSubtotal: food,
      commissionPercent: pct,
      commission: commission,
      shipping: shipping,
      shippingToVendor: toVendor,
      serviceFee: service,
      discount: discount,
    );
  }

  /// Pesanan boleh ikut dicairkan: Lunas, tidak batal, belum pernah dicairkan,
  /// dan (bila disyaratkan) sudah selesai disalurkan.
  static bool isEligible(Donation d, PayoutSettings s) =>
      d.payoutId.isEmpty &&
      d.umkmId.isNotEmpty &&
      d.status != DonationStatus.cancelled &&
      d.paymentConfirmationStatus == PaymentConfirmationStatus.confirmed &&
      (!s.requireCompleted || d.status == DonationStatus.completed);
}
