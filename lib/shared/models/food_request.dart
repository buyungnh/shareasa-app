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

  bool get isActive =>
      status == RequestStatus.submitted ||
      status == RequestStatus.approved ||
      status == RequestStatus.ready;

  FoodRequest copyWith({RequestStatus? status, String? rejectionReason}) => FoodRequest(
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
      );
}
