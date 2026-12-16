import 'package:image_picker/image_picker.dart' show XFile;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../shared/models/models.dart';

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
    this.signupId,
    this.signupDone = false,
    this.avatarUrl,
    this.avatarPath,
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

  /// `pendaftaran_id` di metadata: penanda form Daftar yang membuat akun ini.
  final String? signupId;

  /// `pendaftaran_selesai`: kode sudah cocok & kata sandi tersimpan.
  final bool signupDone;

  /// `profiles.avatar_url` & `profiles.avatar_path` (bucket `profile-pictures`).
  final String? avatarUrl;
  final String? avatarPath;
}

/// Semua akses Supabase Auth & `profiles` dipisah dari UI di sini.
class AuthService {
  static const profilePicturesBucket = 'profile-pictures';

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

  /// Daftar: kirim kode OTP ke email baru. Isi email memakai template "Magic Link"
  /// Supabase, yang harus memuat `{{ .Token }}`. Akun dibuat dengan [data] sebagai
  /// metadata (hanya saat pertama); trigger `handle_new_user` memakai `nama_lengkap`,
  /// `no_hp` & `role` untuk baris `profiles`. Panggilan ulang = kirim ulang kode.
  Future<void> sendSignupOtp(String email, Map<String, dynamic> data) =>
      _client!.auth.signInWithOtp(email: email, shouldCreateUser: true, data: data);

  /// `true`/`false` dari RPC `email_terdaftar` (migration 20261205120000).
  /// `null` bila fungsi belum diterapkan di database → pemanggil memakai cek cadangan.
  Future<bool?> isEmailRegistered(String email) async {
    try {
      final res = await _client!.rpc('email_terdaftar', params: {'p_email': email});
      return res is bool ? res : null;
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202') return null; // fungsi belum ada
      rethrow;
    }
  }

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
    final appMeta = user.appMetadata;
    // Keamanan: hak akses `admin` hanya dibaca dari `profiles.role` atau `app_metadata`,
    // TIDAK PERNAH dari `user_metadata` (yang bisa diubah pengguna).
    final appRole = appMeta['role'] as String?;
    final metaRole = meta['role'] as String?;
    final dbRole = row?['role'] as String?;
    final AppRole role;
    if (dbRole == 'admin' || appRole == 'admin') {
      role = AppRole.admin;
    } else {
      role = AppRole.fromDb(metaRole == 'penerima' ? metaRole : (dbRole ?? metaRole));
    }
    final avatarPath = row?['avatar_path'] as String?;
    var avatarUrl = row?['avatar_url'] as String?;
    if ((avatarUrl == null || avatarUrl.isEmpty) && avatarPath != null && avatarPath.isNotEmpty) {
      avatarUrl = _client!.storage.from(profilePicturesBucket).getPublicUrl(avatarPath);
    }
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
      signupId: meta['pendaftaran_id'] as String?,
      signupDone: meta['pendaftaran_selesai'] == true,
      avatarUrl: avatarUrl,
      avatarPath: avatarPath,
    );
  }

  /// Daftar langkah akhir (sesi sudah aktif setelah kode cocok): simpan kata sandi untuk
  /// masuk berikutnya & tandai pendaftaran selesai (dipakai RPC `email_terdaftar`).
  Future<void> completeSignup(String password) async {
    await _client!.auth.updateUser(
      UserAttributes(password: password, data: {'pendaftaran_selesai': true}),
    );
  }

  /// Isi kolom **Display name** di Supabase Auth (dashboard → Users) dari nama profil,
  /// lewat metadata akun yang sedang login. Sinkron no HP (RPC `sinkron_identitas_auth`)
  /// sengaja tidak dipakai, jadi tidak ada panggilan ke fungsi yang belum ada di server.
  /// Metadata hanya ditulis bila namanya berubah. [phone] diabaikan.
  Future<String?> syncAuthIdentity({required String name, required String phone}) async {
    final user = _client?.auth.currentUser;
    if (_client?.auth.currentSession == null || user == null) return null;
    final trimmed = name.trim();
    if (trimmed.isEmpty) return null;
    final meta = user.userMetadata ?? const <String, dynamic>{};
    if (meta['display_name'] == trimmed && meta['full_name'] == trimmed) return null;
    await _client!.auth.updateUser(UserAttributes(data: {'display_name': trimmed, 'full_name': trimmed}));
    return 'ok';
  }

  /// Lengkapi profil setelah daftar lewat OTP. Peran tidak ikut diubah: kolom `role`
  /// dikunci trigger `protect_profile_fields` dan diisi dari metadata saat akun dibuat.
  Future<void> saveProfileDetails(
    String id, {
    required String name,
    required String phone,
    required String city,
    required String address,
    int? householdSize,
  }) async {
    await _client!.from('profiles').update({
      'nama_lengkap': name,
      'no_hp': phone,
      'kota': city,
      'alamat': address,
      'jumlah_keluarga': ?householdSize,
    }).eq('id', id);
  }

  Future<void> updateProfile({
    required String id,
    required String name,
    required String phone,
  }) async {
    await _client!.from('profiles').update({'nama_lengkap': name, 'no_hp': phone}).eq('id', id);
  }

  /// Lupa kata sandi langkah 1: kirim kode pemulihan. Isi email memakai template
  /// "Reset Password" Supabase, yang harus memuat `{{ .Token }}`.
  Future<void> sendPasswordReset(String email) =>
      _client!.auth.resetPasswordForEmail(email);

  /// Lupa kata sandi langkah 2: cocokkan kode pemulihan → sesi sementara → simpan
  /// kata sandi baru → tutup sesi (pengguna masuk lagi dengan kata sandi baru).
  Future<void> resetPasswordWithCode({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    await _client!.auth.verifyOTP(type: OtpType.recovery, email: email, token: code);
    try {
      await _client.auth.updateUser(UserAttributes(password: newPassword));
    } finally {
      await signOut();
    }
  }

  /// Unggah foto profil ke bucket `profile-pictures` di folder akun sendiri
  /// (aturan Storage: folder pertama = auth.uid()), simpan URL publik & path-nya
  /// ke `profiles.avatar_url` & `profiles.avatar_path`. File lama dihapus agar bersih.
  Future<String> uploadAvatar(XFile file) async {
    final uid = _client!.auth.currentUser!.id;
    String? oldPath;
    try {
      final row = await _client.from('profiles').select('avatar_path').eq('id', uid).maybeSingle();
      oldPath = row?['avatar_path'] as String?;
    } catch (_) {}

    final bytes = await file.readAsBytes();
    final lowerName = file.name.toLowerCase();
    final (ext, mime) = lowerName.endsWith('.png')
        ? ('png', 'image/png')
        : lowerName.endsWith('.webp')
            ? ('webp', 'image/webp')
            : ('jpg', 'image/jpeg');
    final path = '$uid/avatar-${DateTime.now().millisecondsSinceEpoch}.$ext';
    final storage = _client.storage.from(profilePicturesBucket);
    await storage.uploadBinary(
      path,
      bytes,
      fileOptions: FileOptions(upsert: true, contentType: mime),
    );
    final url = storage.getPublicUrl(path);
    await _client.from('profiles').update({'avatar_url': url, 'avatar_path': path}).eq('id', uid);
    try {
      await _client.from('umkm').update({'foto_url': url}).eq('owner_id', uid);
    } catch (_) {}

    if (oldPath != null && oldPath.isNotEmpty && oldPath != path) {
      try {
        await storage.remove([oldPath]);
      } catch (_) {}
    }
    return url;
  }

  /// Hapus foto profil dari database dan bucket `profile-pictures` (kembali ke avatar default).
  Future<void> removeAvatar() async {
    final uid = _client!.auth.currentUser!.id;
    String? oldPath;
    try {
      final row = await _client.from('profiles').select('avatar_path').eq('id', uid).maybeSingle();
      oldPath = row?['avatar_path'] as String?;
    } catch (_) {}
    await _client.from('profiles').update({'avatar_url': null, 'avatar_path': null}).eq('id', uid);
    try {
      await _client.from('umkm').update({'foto_url': null}).eq('owner_id', uid);
    } catch (_) {}
    if (oldPath != null && oldPath.isNotEmpty) {
      try {
        await _client.storage.from(profilePicturesBucket).remove([oldPath]);
      } catch (_) {}
    }
  }

  Future<void> signOut() async {
    if (_client?.auth.currentSession != null) await _client!.auth.signOut();
  }
}
