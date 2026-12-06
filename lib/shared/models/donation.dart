enum DonationType { food, fidyah }

enum DonationMode { umkmSponsor, directFood }

enum DonationStatus { pending, accepted, preparing, ready, completed, cancelled }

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
    required this.receivedBy,
    required this.deliveredAt,
    required this.location,
    required this.note,
    required this.verifiedCode,
    this.rating = 0,
    this.review = '',
  });

  final String photo;
  final String receivedBy;
  final String deliveredAt;
  final String location;
  final String note;
  final String verifiedCode;
  final int rating;
  final String review;

  DonationProof copyWith({int? rating, String? review}) => DonationProof(
        photo: photo,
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
    );
  }
}
