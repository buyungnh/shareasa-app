enum AppRole {
  donor('donatur', 'Donatur', '/donor/home'),
  umkm('umkm', 'Mitra UMKM', '/umkm/home'),
  beneficiary('penerima', 'Penerima Manfaat', '/beneficiary/home'),
  admin('admin', 'Administrator', '/admin/dashboard');

  const AppRole(this.dbValue, this.label, this.homeRoute);

  /// Peran publik yang tersedia untuk pendaftaran & pengguna biasa (bukan Admin).
  static const List<AppRole> publicRoles = [
    AppRole.donor,
    AppRole.umkm,
    AppRole.beneficiary,
  ];

  /// Nilai kolom `profiles.role` di Supabase.
  final String dbValue;
  final String label;
  final String homeRoute;

  bool get isAdmin => this == AppRole.admin;

  static AppRole fromDb(String? value) => switch (value) {
        'umkm' => AppRole.umkm,
        'penerima' || 'beneficiary' => AppRole.beneficiary,
        'admin' => AppRole.admin,
        _ => AppRole.donor,
      };

  /// Segmen URL (`/donor/...`, `/umkm/...`, `/beneficiary/...`, `/admin/...`).
  String get path => name;
}
