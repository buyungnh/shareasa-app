import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../shared/models/models.dart';

/// Hasil pendaftaran: `needsEmailConfirmation` = akun dibuat tapi belum ada sesi.
class SignUpResult {
  const SignUpResult({required this.userId, required this.needsEmailConfirmation});
  final String? userId;
  final bool needsEmailConfirmation;
}

/// Profil minimal dari tabel `profiles` + metadata Supabase Auth.
class RemoteProfile {
  const RemoteProfile({
    required this.id,
    required this.email,
    required this.role,
    this.name = '',
    this.phone = '',
    this.city,
    this.address,
    this.bio,
    this.points,
    this.householdSize,
    this.verified,
  });
  final String id;
  final String email;
  final AppRole role;
  final String name;
  final String phone;

  // Kolom tambahan dari migrasi Fase 8 (null bila belum tersedia).
  final String? city;
  final String? address;
  final String? bio;
  final int? points;
  final int? householdSize;
  final bool? verified;
}

/// Semua akses Supabase Auth & `profiles` dipisah dari UI di sini.
class AuthService {
  AuthService(this._client);

  final SupabaseClient? _client;

  bool get isAvailable => _client != null;
  Session? get currentSession => _client?.auth.currentSession;

  Future<RemoteProfile> signIn(String email, String password) async {
    final res = await _client!.auth.signInWithPassword(email: email, password: password);
    final user = res.user;
    if (user == null) throw const AuthException('Login gagal. Periksa email dan kata sandi.');
    return loadProfile(user);
  }

  /// Kirim kode OTP masuk ke email. `shouldCreateUser: false` → hanya akun yang
  /// sudah terdaftar (akun baru tetap lewat halaman Daftar agar peran terpilih).
  /// Isi email memakai template "Magic Link" Supabase, yang harus memuat `{{ .Token }}`.
  Future<void> sendEmailOtp(String email) =>
      _client!.auth.signInWithOtp(email: email, shouldCreateUser: false);

  /// Cocokkan kode OTP email → sesi Supabase aktif → profil.
  Future<RemoteProfile> verifyEmailOtp(String email, String token) async {
    final res = await _client!.auth.verifyOTP(type: OtpType.email, email: email, token: token);
    final user = res.user;
    if (user == null) throw const AuthException('Token has expired or is invalid', code: 'otp_expired');
    return loadProfile(user);
  }

  Future<RemoteProfile> loadProfile(User user) async {
    Map<String, dynamic>? row;
    try {
      // `*` agar tetap jalan sebelum maupun sesudah migrasi kolom baru.
      row = await _client!.from('profiles').select().eq('id', user.id).maybeSingle();
    } catch (_) {
      // Tabel/kolom belum tersedia → pakai metadata saja.
    }
    final meta = user.userMetadata ?? const {};
    // `penerima` disimpan di metadata sampai constraint `profiles.role` diperluas (Fase 8).
    final metaRole = meta['role'] as String?;
    final dbRole = row?['role'] as String?;
    final role = AppRole.fromDb(metaRole == 'penerima' ? metaRole : (dbRole ?? metaRole));
    return RemoteProfile(
      id: user.id,
      email: user.email ?? '',
      role: role,
      name: (row?['nama_lengkap'] as String?) ?? (meta['nama_lengkap'] as String?) ?? '',
      phone: (row?['no_hp'] as String?) ?? (meta['no_hp'] as String?) ?? '',
      city: row?['kota'] as String?,
      address: row?['alamat'] as String?,
      bio: row?['bio'] as String?,
      points: (row?['poin'] as num?)?.toInt(),
      householdSize: (row?['jumlah_keluarga'] as num?)?.toInt(),
      verified: row?['terverifikasi'] as bool?,
    );
  }

  Future<SignUpResult> signUp({
    required String email,
    required String password,
    required String name,
    required String phone,
    required AppRole role,
  }) async {
    final res = await _client!.auth.signUp(
      email: email,
      password: password,
      data: {'nama_lengkap': name, 'no_hp': phone, 'role': role.dbValue},
    );
    final user = res.user;
    if (user != null && res.session != null) {
      await _upsertProfile(user.id, name: name, phone: phone, role: role);
    }
    return SignUpResult(userId: user?.id, needsEmailConfirmation: res.session == null);
  }

  /// Profil juga dibuat otomatis oleh trigger `on_auth_user_created`;
  /// upsert di sini melengkapi nama, HP & peran.
  Future<void> _upsertProfile(
    String id, {
    required String name,
    required String phone,
    required AppRole role,
  }) async {
    try {
      await _client!.from('profiles').upsert({
        'id': id,
        'nama_lengkap': name,
        'no_hp': phone,
        'role': role.dbValue,
      });
    } on PostgrestException {
      // Constraint lama hanya mengizinkan donatur/umkm → simpan tanpa role.
      await _client!.from('profiles').upsert({'id': id, 'nama_lengkap': name, 'no_hp': phone});
    }
  }

  Future<void> updateProfile({
    required String id,
    required String name,
    required String phone,
  }) async {
    await _client!.from('profiles').update({'nama_lengkap': name, 'no_hp': phone}).eq('id', id);
  }

  Future<void> sendPasswordReset(String email) =>
      _client!.auth.resetPasswordForEmail(email);

  Future<void> signOut() async {
    if (_client?.auth.currentSession != null) await _client!.auth.signOut();
  }
}
