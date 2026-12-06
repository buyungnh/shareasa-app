enum RequestStatus { submitted, approved, ready, received, rejected }

/// Permintaan makanan gratis dari Penerima (tabel `food_requests`).
class FoodRequest {
  const FoodRequest({
    required this.id,
    required this.foodId,
    required this.foodName,
    required this.umkmId,
    required this.umkmName,
    required this.umkmAddress,
    required this.beneficiaryName,
    required this.beneficiaryPhone,
    required this.portions,
    required this.pickupSlot,
    required this.pickupCode,
    required this.status,
    required this.createdAt,
    this.note = '',
    this.rejectionReason = '',
    this.orderCode,
    this.donorName = '',
    this.donorAvatarUrl = '',
    this.umkmAvatarUrl = '',
    this.beneficiaryAvatarUrl = '',
  });

  final String id;
  final String foodId;
  final String foodName;
  final String umkmId;
  final String umkmName;
  final String umkmAddress;
  final String beneficiaryName;
  final String beneficiaryPhone;
  final int portions;
  final String pickupSlot;
  final String pickupCode;
  final RequestStatus status;
  final String createdAt;
  final String note;
  final String rejectionReason;
  final String? orderCode;
  final String donorName;
  final String donorAvatarUrl;
  final String umkmAvatarUrl;
  final String beneficiaryAvatarUrl;

  bool get hasLinkedDonor => (orderCode != null && orderCode!.isNotEmpty) && donorName.isNotEmpty;

  bool get isActive =>
      status == RequestStatus.submitted ||
      status == RequestStatus.approved ||
      status == RequestStatus.ready;

  FoodRequest copyWith({
    RequestStatus? status,
    String? rejectionReason,
    String? orderCode,
    String? donorName,
    String? donorAvatarUrl,
    String? umkmAvatarUrl,
    String? beneficiaryAvatarUrl,
  }) =>
      FoodRequest(
        id: id,
        foodId: foodId,
        foodName: foodName,
        umkmId: umkmId,
        umkmName: umkmName,
        umkmAddress: umkmAddress,
        beneficiaryName: beneficiaryName,
        beneficiaryPhone: beneficiaryPhone,
        portions: portions,
        pickupSlot: pickupSlot,
        pickupCode: pickupCode,
        status: status ?? this.status,
        createdAt: createdAt,
        note: note,
        rejectionReason: rejectionReason ?? this.rejectionReason,
        orderCode: orderCode ?? this.orderCode,
        donorName: donorName ?? this.donorName,
        donorAvatarUrl: donorAvatarUrl ?? this.donorAvatarUrl,
        umkmAvatarUrl: umkmAvatarUrl ?? this.umkmAvatarUrl,
        beneficiaryAvatarUrl: beneficiaryAvatarUrl ?? this.beneficiaryAvatarUrl,
      );
}
