import 'app_role.dart';

class UserProfile {
  const UserProfile({
    required this.id,
    required this.role,
    required this.name,
    required this.email,
    this.phone = '',
    this.city = '',
    this.address = '',
    this.bio = '',
    this.points = 0,
    this.tier = 'Donatur Baru',
    this.hideBalance = false,
    this.householdSize = 1,
    this.verified = false,
    this.umkmId,
    this.storeName = '',
    this.openHours = '',
    this.halalCertified = false,
    this.category = '',
    this.avatarUrl,
    this.avatarPath,
    this.storeLat,
    this.storeLng,
  });

  final String id;
  final AppRole role;
  final String name;
  final String email;
  final String phone;
  final String city;
  final String address;
  final String bio;

  // Donatur
  final int points;
  final String tier;
  final bool hideBalance;

  // Penerima
  final int householdSize;
  final bool verified;

  // UMKM
  final String? umkmId;
  final String storeName;
  final String openHours;
  final bool halalCertified;
  final String category;

  /// Foto profil: URL publik bucket `profile-pictures` Supabase, atau path lokal (akun demo).
  /// `null` → avatar berupa inisial nama / avatar default.
  final String? avatarUrl;

  /// Path objek foto profil di bucket `profile-pictures` Supabase (`<uid>/avatar-...`).
  final String? avatarPath;

  /// UMKM: koordinat toko (`umkm.lat`/`lng`) untuk jarak ke pembeli/penerima.
  final double? storeLat;
  final double? storeLng;

  UserProfile copyWith({
    String? name,
    String? email,
    String? phone,
    String? city,
    String? address,
    String? bio,
    int? points,
    String? tier,
    bool? hideBalance,
    int? householdSize,
    bool? verified,
    String? umkmId,
    String? storeName,
    String? openHours,
    bool? halalCertified,
    String? category,
    String? avatarUrl,
    String? avatarPath,
    bool clearAvatar = false,
    double? storeLat,
    double? storeLng,
  }) {
    return UserProfile(
      id: id,
      role: role,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      city: city ?? this.city,
      address: address ?? this.address,
      bio: bio ?? this.bio,
      points: points ?? this.points,
      tier: tier ?? this.tier,
      hideBalance: hideBalance ?? this.hideBalance,
      householdSize: householdSize ?? this.householdSize,
      verified: verified ?? this.verified,
      umkmId: umkmId ?? this.umkmId,
      storeName: storeName ?? this.storeName,
      openHours: openHours ?? this.openHours,
      halalCertified: halalCertified ?? this.halalCertified,
      category: category ?? this.category,
      avatarUrl: clearAvatar ? null : (avatarUrl ?? this.avatarUrl),
      avatarPath: clearAvatar ? null : (avatarPath ?? this.avatarPath),
      storeLat: storeLat ?? this.storeLat,
      storeLng: storeLng ?? this.storeLng,
    );
  }
}
