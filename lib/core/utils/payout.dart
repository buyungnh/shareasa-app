import '../../shared/models/donation.dart';

/// Aturan keuangan Shareasa: pajak, komisi, dan pencairan dana harian ke dompet vendor.
///
/// Semua pembayaran QRIS masuk ke rekening Admin (Shareasa). Setiap hari pada
/// [payoutHour]:[payoutMinute] WIB, bagian vendor dari pesanan yang memenuhi syarat
/// dipindahkan ke saldo dompet vendor; Admin lalu mentransfer manual & menandainya.
/// Semua angka di sini dapat diubah Admin (tabel `pengaturan_pencairan`).
class PayoutSettings {
  const PayoutSettings({
    this.commissionPercent = 10,
    this.fidyahCommissionPercent = 10,
    this.restaurantTaxPercent = 10,
    this.adminVatPercent = 11,
    this.payoutHour = 23,
    this.payoutMinute = 59,
    this.requireCompleted = true,
    this.minPayout = 0,
    this.gosendShippingToVendor = false,
    this.vendorShippingToVendor = true,
    this.enabled = true,
    this.testMode = false,
  });

  /// Komisi Shareasa (%) dari harga makanan pesanan sponsor.
  final double commissionPercent;

  /// Komisi Shareasa (%) dari nilai fidyah.
  final double fidyahCommissionPercent;

  /// Pajak restoran / PBJT (%) dari harga makanan. Kewajiban warung → diteruskan ke vendor.
  /// 0 = tidak dipungut.
  final double restaurantTaxPercent;

  /// PPN (%) atas biaya admin Shareasa. Disetor Shareasa → bukan keuntungan. 0 = tidak dipungut.
  final double adminVatPercent;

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

  /// MODE UJI: vendor bisa mengeklaim dananya sendiri [testClaimDelay] setelah pesanan
  /// memenuhi syarat cair, tanpa menunggu jadwal harian. Default mati (perilaku produksi).
  final bool testMode;

  /// Lama timer mundur sebelum dana bisa diklaim pada mode uji.
  static const testClaimDelay = Duration(minutes: 1);

  String get timeLabel =>
      '${payoutHour.toString().padLeft(2, '0')}:${payoutMinute.toString().padLeft(2, '0')}';

  PayoutSettings copyWith({
    double? commissionPercent,
    double? fidyahCommissionPercent,
    double? restaurantTaxPercent,
    double? adminVatPercent,
    int? payoutHour,
    int? payoutMinute,
    bool? requireCompleted,
    int? minPayout,
    bool? gosendShippingToVendor,
    bool? vendorShippingToVendor,
    bool? enabled,
    bool? testMode,
  }) =>
      PayoutSettings(
        commissionPercent: commissionPercent ?? this.commissionPercent,
        fidyahCommissionPercent: fidyahCommissionPercent ?? this.fidyahCommissionPercent,
        restaurantTaxPercent: restaurantTaxPercent ?? this.restaurantTaxPercent,
        adminVatPercent: adminVatPercent ?? this.adminVatPercent,
        payoutHour: payoutHour ?? this.payoutHour,
        payoutMinute: payoutMinute ?? this.payoutMinute,
        requireCompleted: requireCompleted ?? this.requireCompleted,
        minPayout: minPayout ?? this.minPayout,
        gosendShippingToVendor: gosendShippingToVendor ?? this.gosendShippingToVendor,
        vendorShippingToVendor: vendorShippingToVendor ?? this.vendorShippingToVendor,
        enabled: enabled ?? this.enabled,
        testMode: testMode ?? this.testMode,
      );

  /// Waktu pencairan berikutnya setelah [now] (waktu lokal perangkat).
  DateTime nextRunAfter(DateTime now) {
    var at = DateTime(now.year, now.month, now.day, payoutHour, payoutMinute);
    if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
    return at;
  }
}

/// Pembulatan rupiah yang sama dengan `round()` PostgreSQL (setengah menjauhi nol).
int roundRupiah(num v) => v.round();

/// Rincian tagihan satu pesanan yang dibayar donatur.
///
/// `total = makanan + pajak restoran + ongkir + biaya admin + PPN biaya admin − diskon`
class OrderCharges {
  const OrderCharges({
    required this.food,
    this.foodTax = 0,
    this.shipping = 0,
    this.adminFee = 0,
    this.adminTax = 0,
    this.discount = 0,
    this.restaurantTaxPercent = 0,
    this.adminVatPercent = 0,
  });

  /// Hitung tagihan dari aturan yang berlaku. Fidyah tidak dikenai pajak.
  factory OrderCharges.compute({
    required int food,
    int shipping = 0,
    int adminFee = 0,
    int discount = 0,
    required PayoutSettings settings,
    bool fidyah = false,
  }) {
    final restoPct = fidyah ? 0.0 : settings.restaurantTaxPercent;
    final vatPct = fidyah ? 0.0 : settings.adminVatPercent;
    final foodTax = roundRupiah(food * restoPct / 100);
    final adminTax = roundRupiah(adminFee * vatPct / 100);
    final gross = food + foodTax + shipping + adminFee + adminTax;
    return OrderCharges(
      food: food,
      foodTax: foodTax,
      shipping: shipping,
      adminFee: adminFee,
      adminTax: adminTax,
      discount: discount.clamp(0, gross),
      restaurantTaxPercent: restoPct,
      adminVatPercent: vatPct,
    );
  }

  /// Rincian dari pesanan yang sudah tersimpan.
  factory OrderCharges.of(Donation d) {
    final shipping = d.shippingFee < 0 ? 0 : d.shippingFee;
    final adminFee = d.serviceFee < 0 ? 0 : d.serviceFee;
    final discount = d.discountAmount < 0 ? 0 : d.discountAmount;
    final food = (d.totalAmount - shipping - adminFee - d.foodTax - d.adminTax + discount).clamp(0, 1 << 40).toInt();
    return OrderCharges(
      food: food,
      foodTax: d.foodTax,
      shipping: shipping,
      adminFee: adminFee,
      adminTax: d.adminTax,
      discount: discount,
      restaurantTaxPercent: food == 0 ? 0 : d.foodTax * 100 / food,
      adminVatPercent: adminFee == 0 ? 0 : d.adminTax * 100 / adminFee,
    );
  }

  final int food;
  final int foodTax;
  final int shipping;
  final int adminFee;
  final int adminTax;
  final int discount;
  final double restaurantTaxPercent;
  final double adminVatPercent;

  /// Sebelum diskon.
  int get gross => food + foodTax + shipping + adminFee + adminTax;

  /// Yang dibayar donatur.
  int get total => gross - discount;

  int get totalTax => foodTax + adminTax;

  OrderCharges withDiscount(int value) => OrderCharges(
        food: food,
        foodTax: foodTax,
        shipping: shipping,
        adminFee: adminFee,
        adminTax: adminTax,
        discount: value.clamp(0, gross),
        restaurantTaxPercent: restaurantTaxPercent,
        adminVatPercent: adminVatPercent,
      );

  /// Jumlahkan beberapa pesanan (mis. satu checkout keranjang).
  static OrderCharges sum(Iterable<OrderCharges> all) {
    var food = 0, foodTax = 0, shipping = 0, adminFee = 0, adminTax = 0, discount = 0;
    double resto = 0, vat = 0;
    for (final c in all) {
      food += c.food;
      foodTax += c.foodTax;
      shipping += c.shipping;
      adminFee += c.adminFee;
      adminTax += c.adminTax;
      discount += c.discount;
      if (c.restaurantTaxPercent > 0) resto = c.restaurantTaxPercent;
      if (c.adminVatPercent > 0) vat = c.adminVatPercent;
    }
    return OrderCharges(
      food: food,
      foodTax: foodTax,
      shipping: shipping,
      adminFee: adminFee,
      adminTax: adminTax,
      discount: discount,
      restaurantTaxPercent: resto,
      adminVatPercent: vat,
    );
  }

  /// Bagi [discount] ke beberapa pesanan berurutan tanpa membuat total pesanan mana pun
  /// negatif, sehingga jumlah diskon yang ditagihkan sama persis dengan yang ditampilkan.
  static List<OrderCharges> allocateDiscount(List<OrderCharges> orders, int discount) {
    var left = discount < 0 ? 0 : discount;
    return [
      for (final o in orders)
        () {
          final take = left > o.gross ? o.gross : left;
          left -= take;
          return o.withDiscount(take);
        }(),
    ];
  }
}

/// Rincian pembagian uang satu pesanan antara vendor, Shareasa, dan pajak.
///
/// `total = bagian vendor + keuntungan Shareasa + PPN (disetor Shareasa)`.
class RevenueSplit {
  const RevenueSplit({
    required this.charges,
    required this.commissionPercent,
    required this.commission,
    required this.shippingToVendor,
  });

  final OrderCharges charges;
  final double commissionPercent;

  /// Komisi Shareasa dari nilai makanan (sebelum pajak).
  final int commission;

  /// Ongkir yang menjadi hak vendor.
  final int shippingToVendor;

  int get total => charges.total;
  int get foodSubtotal => charges.food;
  int get shipping => charges.shipping;
  int get serviceFee => charges.adminFee;
  int get discount => charges.discount;

  /// Pajak restoran: diteruskan ke vendor untuk disetor vendor.
  int get foodTax => charges.foodTax;

  /// PPN atas biaya admin: ditahan Shareasa untuk disetor.
  int get adminTax => charges.adminTax;

  /// Yang masuk ke dompet vendor (sudah termasuk pajak restoran yang wajib disetor vendor).
  int get vendorShare => foodSubtotal - commission + shippingToVendor + foodTax;

  /// Pendapatan bersih vendor setelah menyetor pajak restoran.
  int get vendorNetIncome => vendorShare - foodTax;

  /// Ongkir yang tetap di Admin (mis. untuk membayar driver GoSend).
  int get shippingKeptByAdmin => shipping - shippingToVendor;

  /// Keuntungan bersih Shareasa = komisi + biaya admin + ongkir GoSend − diskon voucher.
  /// (PPN tidak termasuk karena disetor ke negara.)
  int get platformShare => total - vendorShare - adminTax;

  /// Keuntungan operasional Shareasa (ongkir GoSend dipakai membayar driver).
  int get platformProfitAfterCourier => platformShare - shippingKeptByAdmin;
}

abstract final class Payout {
  static bool isVendorDelivery(Donation d) => d.courier.toLowerCase().contains('vendor');

  static RevenueSplit split(Donation d, PayoutSettings s) {
    final c = OrderCharges.of(d);
    final pct = d.isFidyah ? s.fidyahCommissionPercent : s.commissionPercent;
    final commission = roundRupiah(c.food * pct / 100).clamp(0, c.food);
    final toVendor = isVendorDelivery(d)
        ? (s.vendorShippingToVendor ? c.shipping : 0)
        : (s.gosendShippingToVendor ? c.shipping : 0);
    return RevenueSplit(
      charges: c,
      commissionPercent: pct,
      commission: commission,
      shippingToVendor: toVendor,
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
