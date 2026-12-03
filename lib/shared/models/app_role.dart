enum AppRole {
  donor('donatur', 'Donatur', '/donor/home'),
  umkm('umkm', 'Mitra UMKM', '/umkm/home'),
  beneficiary('penerima', 'Penerima Manfaat', '/beneficiary/home');

  const AppRole(this.dbValue, this.label, this.homeRoute);

  /// Nilai kolom `profiles.role` di Supabase.
  final String dbValue;
  final String label;
  final String homeRoute;

  static AppRole fromDb(String? value) => switch (value) {
        'umkm' => AppRole.umkm,
        'penerima' || 'beneficiary' => AppRole.beneficiary,
        _ => AppRole.donor,
      };

  /// Segmen URL (`/donor/...`, `/umkm/...`, `/beneficiary/...`).
  String get path => name;
}
