import 'donation.dart';

/// Draf alur multi-langkah (form → ringkasan → konfirmasi), seperti `state.drafts` di prototipe.
class DonationDraft {
  const DonationDraft({
    this.mode = DonationMode.umkmSponsor,
    this.foodId = 'food-01',
    this.portions = 5,
    this.customFoodName = '',
    this.customDietary = 'Halal',
    this.customCookingTime = '10:00',
    this.customExpiryTime = '17:00',
    this.customPickupAddress = '',
    this.scheduledDate = 'Hari Ini, 12.00 WIB',
    this.paymentMethod = 'QRIS',
    this.note = '',
    this.targetRecipientId = '',
  });

  final DonationMode mode;
  final String foodId;
  final int portions;
  final String customFoodName;
  final String customDietary;
  final String customCookingTime;
  final String customExpiryTime;
  final String customPickupAddress;
  final String scheduledDate;
  final String paymentMethod;
  final String note;

  /// Lembaga tujuan dari direktori Surabaya; `''` = tidak dipilih.
  final String targetRecipientId;

  DonationDraft copyWith({
    DonationMode? mode,
    String? foodId,
    int? portions,
    String? customFoodName,
    String? customDietary,
    String? customCookingTime,
    String? customExpiryTime,
    String? customPickupAddress,
    String? scheduledDate,
    String? paymentMethod,
    String? note,
    String? targetRecipientId,
  }) =>
      DonationDraft(
        mode: mode ?? this.mode,
        foodId: foodId ?? this.foodId,
        portions: portions ?? this.portions,
        customFoodName: customFoodName ?? this.customFoodName,
        customDietary: customDietary ?? this.customDietary,
        customCookingTime: customCookingTime ?? this.customCookingTime,
        customExpiryTime: customExpiryTime ?? this.customExpiryTime,
        customPickupAddress: customPickupAddress ?? this.customPickupAddress,
        scheduledDate: scheduledDate ?? this.scheduledDate,
        paymentMethod: paymentMethod ?? this.paymentMethod,
        note: note ?? this.note,
        targetRecipientId: targetRecipientId ?? this.targetRecipientId,
      );
}

class FidyahDraft {
  const FidyahDraft({
    this.days = 5,
    this.people = 1,
    this.ratePerDay = 60000,
    this.donorName = '',
    this.donorPhone = '',
    this.niat = '',
    this.paymentMethod = 'QRIS',
    this.umkmId = 'umkm-03',
    this.targetRecipientId = '',
  });

  final int days;
  final int people;
  final int ratePerDay;
  final String donorName;
  final String donorPhone;
  final String niat;
  final String paymentMethod;
  final String umkmId;

  /// Lembaga tujuan dari direktori Surabaya; `''` = tidak dipilih.
  final String targetRecipientId;

  FidyahDraft copyWith({
    int? days,
    int? people,
    int? ratePerDay,
    String? donorName,
    String? donorPhone,
    String? niat,
    String? paymentMethod,
    String? umkmId,
    String? targetRecipientId,
  }) =>
      FidyahDraft(
        days: days ?? this.days,
        people: people ?? this.people,
        ratePerDay: ratePerDay ?? this.ratePerDay,
        donorName: donorName ?? this.donorName,
        donorPhone: donorPhone ?? this.donorPhone,
        niat: niat ?? this.niat,
        paymentMethod: paymentMethod ?? this.paymentMethod,
        umkmId: umkmId ?? this.umkmId,
        targetRecipientId: targetRecipientId ?? this.targetRecipientId,
      );
}

class RequestDraft {
  const RequestDraft({
    this.foodId = 'food-01',
    this.portions = 1,
    this.pickupSlot = 'Hari Ini, 12.00 – 13.30 WIB',
    this.note = '',
  });

  final String foodId;
  final int portions;
  final String pickupSlot;
  final String note;

  RequestDraft copyWith({String? foodId, int? portions, String? pickupSlot, String? note}) =>
      RequestDraft(
        foodId: foodId ?? this.foodId,
        portions: portions ?? this.portions,
        pickupSlot: pickupSlot ?? this.pickupSlot,
        note: note ?? this.note,
      );
}

class BeneficiaryFilters {
  const BeneficiaryFilters({
    this.query = '',
    this.category = 'Semua',
    this.dietary = 'Semua',
    this.maxDistance = 10,
    this.sortBy = 'nearest',
    this.recentSearches = const ['Nasi Ayam', 'Sayur Lodeh', 'Roti'],
  });

  final String query;
  final String category;
  final String dietary;
  final double maxDistance;

  /// `nearest` | `stock` | `expiry`
  final String sortBy;
  final List<String> recentSearches;

  /// Jumlah filter aktif (badge di katalog) — sama dengan prototipe (urutan tidak dihitung).
  int get activeCount =>
      (category != 'Semua' ? 1 : 0) + (dietary != 'Semua' ? 1 : 0) + (maxDistance < 10 ? 1 : 0);

  BeneficiaryFilters copyWith({
    String? query,
    String? category,
    String? dietary,
    double? maxDistance,
    String? sortBy,
    List<String>? recentSearches,
  }) =>
      BeneficiaryFilters(
        query: query ?? this.query,
        category: category ?? this.category,
        dietary: dietary ?? this.dietary,
        maxDistance: maxDistance ?? this.maxDistance,
        sortBy: sortBy ?? this.sortBy,
        recentSearches: recentSearches ?? this.recentSearches,
      );
}

class DonorFilters {
  const DonorFilters({this.query = '', this.category = 'Semua', this.sortBy = 'popular'});

  final String query;
  final String category;

  /// `popular` | `cheapest` | `nearest`
  final String sortBy;

  DonorFilters copyWith({String? query, String? category, String? sortBy}) => DonorFilters(
        query: query ?? this.query,
        category: category ?? this.category,
        sortBy: sortBy ?? this.sortBy,
      );
}

class AppSettings {
  const AppSettings({
    this.pushNotifications = true,
    this.donationUpdates = true,
    this.nearbyFoodAlerts = true,
    this.compactCards = false,
  });

  final bool pushNotifications;
  final bool donationUpdates;
  final bool nearbyFoodAlerts;
  final bool compactCards;

  AppSettings copyWith({
    bool? pushNotifications,
    bool? donationUpdates,
    bool? nearbyFoodAlerts,
    bool? compactCards,
  }) =>
      AppSettings(
        pushNotifications: pushNotifications ?? this.pushNotifications,
        donationUpdates: donationUpdates ?? this.donationUpdates,
        nearbyFoodAlerts: nearbyFoodAlerts ?? this.nearbyFoodAlerts,
        compactCards: compactCards ?? this.compactCards,
      );
}
