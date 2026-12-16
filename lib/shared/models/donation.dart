enum DonationType { food, fidyah }

enum DonationMode { umkmSponsor, directFood }

enum DonationStatus { pending, accepted, preparing, ready, completed, cancelled }

enum PaymentPartyApproval {
  pending,
  approved,
  rejected;

  static PaymentPartyApproval fromDb(String? raw) => switch (raw) {
        'disetujui' => PaymentPartyApproval.approved,
        'ditolak' => PaymentPartyApproval.rejected,
        _ => PaymentPartyApproval.pending,
      };

  String get dbValue => switch (this) {
        PaymentPartyApproval.approved => 'disetujui',
        PaymentPartyApproval.rejected => 'ditolak',
        PaymentPartyApproval.pending => 'menunggu',
      };

  String get label => switch (this) {
        PaymentPartyApproval.approved => 'Disetujui',
        PaymentPartyApproval.rejected => 'Ditolak',
        PaymentPartyApproval.pending => 'Menunggu',
      };
}

enum PaymentConfirmationStatus {
  simulated,
  awaitingUpload,
  awaitingConfirmation,
  confirmed,
  rejected,
  notRequired;

  static PaymentConfirmationStatus fromDb(String? raw, {bool hasProof = false}) {
    switch (raw) {
      case 'menunggu_konfirmasi':
        return PaymentConfirmationStatus.awaitingConfirmation;
      case 'lunas':
        return PaymentConfirmationStatus.confirmed;
      case 'gagal':
        return PaymentConfirmationStatus.rejected;
      case 'tidak_perlu':
        return PaymentConfirmationStatus.notRequired;
      case 'menunggu':
        return hasProof
            ? PaymentConfirmationStatus.awaitingConfirmation
            : PaymentConfirmationStatus.awaitingUpload;
      case 'simulasi':
      default:
        return hasProof
            ? PaymentConfirmationStatus.awaitingConfirmation
            : PaymentConfirmationStatus.simulated;
    }
  }

  String get label => switch (this) {
        PaymentConfirmationStatus.simulated => 'Simulasi',
        PaymentConfirmationStatus.awaitingUpload => 'Belum Unggah Bukti',
        PaymentConfirmationStatus.awaitingConfirmation => 'Menunggu ACC Admin & UMKM',
        PaymentConfirmationStatus.confirmed => 'Lunas · Terkonfirmasi',
        PaymentConfirmationStatus.rejected => 'Bukti Ditolak',
        PaymentConfirmationStatus.notRequired => 'Tidak Perlu Bayar',
      };
}

class TimelineStep {
  const TimelineStep({
    required this.key,
    required this.label,
    required this.desc,
    this.time = '-',
    this.done = false,
    this.current = false,
  });

  final String key;
  final String label;
  final String desc;
  final String time;
  final bool done;
  final bool current;

  TimelineStep copyWith({String? time, bool? done, bool? current, String? desc}) => TimelineStep(
        key: key,
        label: label,
        desc: desc ?? this.desc,
        time: time ?? this.time,
        done: done ?? this.done,
        current: current ?? this.current,
      );
}

class LiveTracking {
  const LiveTracking({
    required this.courierName,
    required this.courierPhone,
    required this.originLabel,
    required this.destinationLabel,
    required this.currentLocation,
    this.coords = '',
    this.eta = '',
    this.progressStep = 0,
    this.lastUpdated = 'Baru saja',
  });

  final String courierName;
  final String courierPhone;
  final String originLabel;
  final String destinationLabel;
  final String currentLocation;
  final String coords;
  final String eta;

  /// 0..4 di sepanjang rute.
  final int progressStep;
  final String lastUpdated;

  LiveTracking copyWith({
    String? currentLocation,
    String? eta,
    int? progressStep,
    String? lastUpdated,
  }) =>
      LiveTracking(
        courierName: courierName,
        courierPhone: courierPhone,
        originLabel: originLabel,
        destinationLabel: destinationLabel,
        currentLocation: currentLocation ?? this.currentLocation,
        coords: coords,
        eta: eta ?? this.eta,
        progressStep: progressStep ?? this.progressStep,
        lastUpdated: lastUpdated ?? this.lastUpdated,
      );
}

class DonationProof {
  const DonationProof({
    required this.photo,
    this.photos = const [],
    required this.receivedBy,
    required this.deliveredAt,
    required this.location,
    required this.note,
    required this.verifiedCode,
    this.rating = 0,
    this.review = '',
  });

  final String photo;
  final List<String> photos;
  final String receivedBy;
  final String deliveredAt;
  final String location;
  final String note;
  final String verifiedCode;
  final int rating;
  final String review;

  /// Semua foto bukti penyerahan (utama + tambahan) tanpa duplikat atau string kosong.
  List<String> get allPhotos {
    final seen = <String>{};
    final result = <String>[];
    for (final raw in [photo, ...photos]) {
      final p = raw.trim();
      if (p.isNotEmpty && seen.add(p)) result.add(p);
    }
    return result;
  }

  DonationProof copyWith({int? rating, String? review, List<String>? photos}) => DonationProof(
        photo: photo,
        photos: photos ?? this.photos,
        receivedBy: receivedBy,
        deliveredAt: deliveredAt,
        location: location,
        note: note,
        verifiedCode: verifiedCode,
        rating: rating ?? this.rating,
        review: review ?? this.review,
      );
}

/// Donasi makanan & pembayaran Fidyah (satu tabel `donations` di rencana Supabase).
class Donation {
  const Donation({
    required this.id,
    required this.type,
    required this.foodName,
    required this.umkmId,
    required this.umkmName,
    required this.donorName,
    required this.portions,
    required this.totalAmount,
    required this.paymentMethod,
    required this.status,
    required this.createdAt,
    required this.scheduledDate,
    this.mode = DonationMode.umkmSponsor,
    this.foodId,
    this.unitPrice = 0,
    this.note = '',
    this.fidyahDays = 0,
    this.fidyahPeople = 0,
    this.ratePerDay = 0,
    this.niat = '',
    this.customDietary = '',
    this.customCookingTime = '',
    this.customExpiryTime = '',
    this.customPickupAddress = '',
    this.liveTracking,
    this.proof,
    this.timeline = const [],
    this.isSimulated = false,
    this.targetRecipientId = '',
    this.donorAvatarUrl = '',
    this.umkmAvatarUrl = '',
    this.beneficiaryName = '',
    this.beneficiaryAvatarUrl = '',
    this.courier = 'Relawan Shareasa',
    this.shippingFee = 0,
    this.serviceFee = 0,
    this.distanceKm,
    this.trackingNumber = '',
    this.deliveryAddress = '',
    this.voucherCode = '',
    this.discountAmount = 0,
    this.currency = 'IDR',
    this.gatewayRef = '',
    this.paymentProofUrl = '',
    this.paymentNote = '',
    this.paymentStatusDb = 'simulasi',
    this.paymentUploadedAt = '',
    this.paymentConfirmedAt = '',
    this.paymentRejectionReason = '',
    this.adminPaymentApproval = PaymentPartyApproval.pending,
    this.umkmPaymentApproval = PaymentPartyApproval.pending,
    this.adminPaymentRejectionReason = '',
    this.umkmPaymentRejectionReason = '',
    this.creditedToWallet = false,
    this.vendorShareAmount,
    this.payoutId = '',
    this.foodTax = 0,
    this.adminTax = 0,
    this.paidOutAt = '',
  });

  final String id;
  final DonationType type;
  final DonationMode mode;
  final String? foodId;
  final String foodName;
  final String umkmId;
  final String umkmName;
  final String donorName;
  final int portions;
  final int unitPrice;
  final int totalAmount;
  final String paymentMethod;
  final DonationStatus status;
  final String createdAt;
  final String scheduledDate;
  final String note;

  // Fidyah
  final int fidyahDays;
  final int fidyahPeople;
  final int ratePerDay;
  final String niat;

  // Donasi makanan langsung
  final String customDietary;
  final String customCookingTime;
  final String customExpiryTime;
  final String customPickupAddress;

  final LiveTracking? liveTracking;
  final DonationProof? proof;
  final List<TimelineStep> timeline;

  /// `true` bila transaksi dibuat lewat pembayaran simulasi (belum ada payment gateway).
  final bool isSimulated;

  /// Lembaga penerima tujuan dari direktori Surabaya (kosong = tidak dipilih).
  final String targetRecipientId;

  /// Informasi pihak terkait untuk percakapan 3 pihak.
  final String donorAvatarUrl;
  final String umkmAvatarUrl;
  final String beneficiaryName;
  final String beneficiaryAvatarUrl;

  /// Logistik, voucher, mata uang, dan referensi payment gateway.
  final String courier;
  final int shippingFee;

  /// Biaya layanan Shareasa per pesanan (`orders.biaya_layanan`).
  final int serviceFee;

  /// Jarak toko ke tujuan yang dipakai menghitung ongkir (`orders.jarak_km`).
  final double? distanceKm;
  final String trackingNumber;
  final String deliveryAddress;
  final String voucherCode;
  final int discountAmount;
  final String currency;
  final String gatewayRef;

  /// Bukti pembayaran donatur & status konfirmasi Admin + UMKM.
  final String paymentProofUrl;
  final String paymentNote;
  final String paymentStatusDb;
  final String paymentUploadedAt;
  final String paymentConfirmedAt;
  final String paymentRejectionReason;
  final PaymentPartyApproval adminPaymentApproval;
  final PaymentPartyApproval umkmPaymentApproval;
  final String adminPaymentRejectionReason;
  final String umkmPaymentRejectionReason;
  final bool creditedToWallet;
  final int? vendorShareAmount;

  /// Id batch pencairan harian (kosong = belum dicairkan ke dompet vendor).
  final String payoutId;
  final String paidOutAt;

  /// Pajak restoran (dari harga makanan) — diteruskan ke vendor untuk disetor.
  final int foodTax;

  /// PPN atas biaya admin — ditahan Shareasa untuk disetor.
  final int adminTax;
  bool get isPaidOut => payoutId.isNotEmpty;

  bool get hasPaymentProof => paymentProofUrl.isNotEmpty;
  PaymentConfirmationStatus get paymentConfirmationStatus =>
      PaymentConfirmationStatus.fromDb(paymentStatusDb, hasProof: hasPaymentProof);
  bool get isFullyPaymentConfirmed =>
      paymentConfirmationStatus == PaymentConfirmationStatus.confirmed;
  bool get needsAdminPaymentAcc =>
      !isDirect &&
      !isFullyPaymentConfirmed &&
      paymentConfirmationStatus != PaymentConfirmationStatus.notRequired &&
      (hasPaymentProof ||
          paymentConfirmationStatus == PaymentConfirmationStatus.awaitingConfirmation ||
          paymentConfirmationStatus == PaymentConfirmationStatus.rejected) &&
      adminPaymentApproval != PaymentPartyApproval.approved;
  bool get needsUmkmPaymentAcc =>
      !isDirect &&
      !isFullyPaymentConfirmed &&
      paymentConfirmationStatus != PaymentConfirmationStatus.notRequired &&
      (hasPaymentProof ||
          paymentConfirmationStatus == PaymentConfirmationStatus.awaitingConfirmation ||
          paymentConfirmationStatus == PaymentConfirmationStatus.rejected) &&
      umkmPaymentApproval != PaymentPartyApproval.approved;
  bool get needsPaymentUpload =>
      !isDirect &&
      paymentConfirmationStatus != PaymentConfirmationStatus.confirmed &&
      paymentConfirmationStatus != PaymentConfirmationStatus.notRequired;

  bool get hasBeneficiary => beneficiaryName.isNotEmpty;

  bool get isFidyah => type == DonationType.fidyah;
  bool get isDirect => mode == DonationMode.directFood;
  bool get isActive =>
      status != DonationStatus.completed && status != DonationStatus.cancelled;

  Donation copyWith({
    DonationStatus? status,
    List<TimelineStep>? timeline,
    LiveTracking? liveTracking,
    DonationProof? proof,
    String? donorAvatarUrl,
    String? umkmAvatarUrl,
    String? beneficiaryName,
    String? beneficiaryAvatarUrl,
    String? courier,
    int? shippingFee,
    int? serviceFee,
    double? distanceKm,
    String? trackingNumber,
    String? deliveryAddress,
    String? voucherCode,
    int? discountAmount,
    String? currency,
    String? gatewayRef,
    String? paymentProofUrl,
    String? paymentNote,
    String? paymentStatusDb,
    String? paymentUploadedAt,
    String? paymentConfirmedAt,
    String? paymentRejectionReason,
    PaymentPartyApproval? adminPaymentApproval,
    PaymentPartyApproval? umkmPaymentApproval,
    String? adminPaymentRejectionReason,
    String? umkmPaymentRejectionReason,
    bool? creditedToWallet,
    int? vendorShareAmount,
    String? payoutId,
    String? paidOutAt,
    int? foodTax,
    int? adminTax,
  }) {
    return Donation(
      id: id,
      type: type,
      mode: mode,
      foodId: foodId,
      foodName: foodName,
      umkmId: umkmId,
      umkmName: umkmName,
      donorName: donorName,
      portions: portions,
      unitPrice: unitPrice,
      totalAmount: totalAmount,
      paymentMethod: paymentMethod,
      status: status ?? this.status,
      createdAt: createdAt,
      scheduledDate: scheduledDate,
      note: note,
      fidyahDays: fidyahDays,
      fidyahPeople: fidyahPeople,
      ratePerDay: ratePerDay,
      niat: niat,
      customDietary: customDietary,
      customCookingTime: customCookingTime,
      customExpiryTime: customExpiryTime,
      customPickupAddress: customPickupAddress,
      liveTracking: liveTracking ?? this.liveTracking,
      proof: proof ?? this.proof,
      timeline: timeline ?? this.timeline,
      isSimulated: isSimulated,
      targetRecipientId: targetRecipientId,
      donorAvatarUrl: donorAvatarUrl ?? this.donorAvatarUrl,
      umkmAvatarUrl: umkmAvatarUrl ?? this.umkmAvatarUrl,
      beneficiaryName: beneficiaryName ?? this.beneficiaryName,
      beneficiaryAvatarUrl: beneficiaryAvatarUrl ?? this.beneficiaryAvatarUrl,
      courier: courier ?? this.courier,
      shippingFee: shippingFee ?? this.shippingFee,
      serviceFee: serviceFee ?? this.serviceFee,
      distanceKm: distanceKm ?? this.distanceKm,
      trackingNumber: trackingNumber ?? this.trackingNumber,
      deliveryAddress: deliveryAddress ?? this.deliveryAddress,
      voucherCode: voucherCode ?? this.voucherCode,
      discountAmount: discountAmount ?? this.discountAmount,
      currency: currency ?? this.currency,
      gatewayRef: gatewayRef ?? this.gatewayRef,
      paymentProofUrl: paymentProofUrl ?? this.paymentProofUrl,
      paymentNote: paymentNote ?? this.paymentNote,
      paymentStatusDb: paymentStatusDb ?? this.paymentStatusDb,
      paymentUploadedAt: paymentUploadedAt ?? this.paymentUploadedAt,
      paymentConfirmedAt: paymentConfirmedAt ?? this.paymentConfirmedAt,
      paymentRejectionReason: paymentRejectionReason ?? this.paymentRejectionReason,
      adminPaymentApproval: adminPaymentApproval ?? this.adminPaymentApproval,
      umkmPaymentApproval: umkmPaymentApproval ?? this.umkmPaymentApproval,
      adminPaymentRejectionReason: adminPaymentRejectionReason ?? this.adminPaymentRejectionReason,
      umkmPaymentRejectionReason: umkmPaymentRejectionReason ?? this.umkmPaymentRejectionReason,
      creditedToWallet: creditedToWallet ?? this.creditedToWallet,
      vendorShareAmount: vendorShareAmount ?? this.vendorShareAmount,
      payoutId: payoutId ?? this.payoutId,
      paidOutAt: paidOutAt ?? this.paidOutAt,
      foodTax: foodTax ?? this.foodTax,
      adminTax: adminTax ?? this.adminTax,
    );
  }
}
