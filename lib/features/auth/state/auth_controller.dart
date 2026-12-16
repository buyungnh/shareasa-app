import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/providers.dart';
import '../../../shared/data/mock_seed.dart';
import '../../../shared/models/models.dart';
import '../../../shared/data/sync_service.dart';
import '../../../shared/state/app_store.dart';
import '../services/auth_service.dart';

/// Isian form Daftar (AUTH-04): data diri, peran, email & kata sandi yang menunggu
/// kode OTP di halaman Verifikasi Email.
class SignupForm {
  const SignupForm({
    required this.role,
    required this.email,
    required this.password,
    required this.name,
    required this.phone,
    required this.city,
    required this.address,
    required this.signupId,
    this.storeName = '',
    this.openHours = '',
    this.householdSize = 1,
  });

  /// Penanda acak per pendaftaran, disimpan di metadata akun baru (`pendaftaran_id`).
  /// Setelah kode cocok, akun yang tidak membawa penanda ini berarti akun lama.
  final String signupId;

  static String newSignupId() {
    final r = Random.secure();
    return List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }

  final AppRole role;
  final String email;

  /// Disimpan ke akun setelah kode cocok (untuk masuk berikutnya dengan email + kata sandi).
  final String password;
  final String name;
  final String phone;
  final String city;
  final String address;

  /// UMKM: dipakai saat baris toko dibuat pertama kali.
  final String storeName;
  final String openHours;

  /// Penerima.
  final int householdSize;

  /// Metadata akun baru → trigger `handle_new_user` mengisi `profiles` (termasuk peran).
  Map<String, dynamic> get metadata => {
        'nama_lengkap': name,
        'no_hp': phone,
        'role': role.dbValue,
        'pendaftaran_id': signupId,
      };
}

class AuthState {
  const AuthState({
    this.isLoggedIn = false,
    this.role = AppRole.donor,
    this.isDemo = false,
    this.onboardingSeen = false,
    this.userId,
    this.pendingSignup,
  });

  final bool isLoggedIn;
  final AppRole role;

  /// Sesi demo lokal (tombol "Masuk Cepat Demo") — tanpa akun Supabase.
  final bool isDemo;
  final bool onboardingSeen;
  final String? userId;

  /// Form Daftar yang kodenya sudah dikirim, menunggu verifikasi (AUTH-04 → AUTH-04b).
  final SignupForm? pendingSignup;

  AuthState copyWith({
    bool? isLoggedIn,
    AppRole? role,
    bool? isDemo,
    bool? onboardingSeen,
    String? userId,
    SignupForm? pendingSignup,
    bool clearPending = false,
  }) =>
      AuthState(
        isLoggedIn: isLoggedIn ?? this.isLoggedIn,
        role: role ?? this.role,
        isDemo: isDemo ?? this.isDemo,
        onboardingSeen: onboardingSeen ?? this.onboardingSeen,
        userId: userId ?? this.userId,
        pendingSignup: clearPending ? null : (pendingSignup ?? this.pendingSignup),
      );
}

/// Galat yang aman ditampilkan ke pengguna.
class AuthFailure implements Exception {
  const AuthFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Form Daftar memakai email yang sudah punya akun (satu email = satu akun).
class EmailAlreadyRegistered extends AuthFailure {
  const EmailAlreadyRegistered()
      : super('Email ini sudah terdaftar. Gunakan email lain untuk akun baru, '
            'atau masuk lewat "Sudah punya akun? Masuk".');
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);

class AuthController extends Notifier<AuthState> {
  static const _onboardingKey = 'shareasa_onboarding_seen';
  StreamSubscription<dynamic>? _authSub;

  @override
  AuthState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final seen = prefs.getBool(_onboardingKey) ?? false;
    final client = ref.watch(supabaseClientProvider);
    if (client != null) {
      _authSub?.cancel();
      _authSub = client.auth.onAuthStateChange.listen(_handleAuthChange);
      ref.onDispose(() {
        _authSub?.cancel();
        _authSub = null;
      });
    }
    final session = ref.read(authServiceProvider).currentSession;
    if (session != null) {
      // Sesi Supabase lama: tentukan peran awal secara sinkron dari metadata agar refresh tidak mental ke /donor/home.
      final appMetaRole = session.user.appMetadata['role'] as String?;
      final userMetaRole = session.user.userMetadata?['role'] as String?;
      final initialRole = appMetaRole == 'admin'
          ? AppRole.admin
          : AppRole.fromDb(userMetaRole);
      Future.microtask(() => _restore(session.user));
      return AuthState(
        isLoggedIn: true,
        onboardingSeen: seen,
        userId: session.user.id,
        role: initialRole,
      );
    }
    return AuthState(onboardingSeen: seen);
  }

  void _handleAuthChange(dynamic data) {
    if (state.isDemo || state.pendingSignup != null) return;
    final event = data.event as AuthChangeEvent?;
    final session = data.session as Session?;
    if (event == AuthChangeEvent.signedOut) {
      if (state.isLoggedIn && !state.isDemo) {
        state = AuthState(onboardingSeen: state.onboardingSeen);
      }
      return;
    }
    if (session != null &&
        (event == AuthChangeEvent.signedIn ||
            event == AuthChangeEvent.tokenRefreshed ||
            event == AuthChangeEvent.userUpdated)) {
      if (session.user.id != state.userId) {
        Future.microtask(() => _restore(session.user));
      }
    }
  }

  /// Sinkronkan ulang state tab saat sesi Supabase berubah (mis. login akun lain di tab lain).
  Future<void> reconcileActiveSession() async {
    if (state.isDemo) return;
    final session = ref.read(authServiceProvider).currentSession;
    if (session == null) {
      if (state.isLoggedIn) {
        state = AuthState(onboardingSeen: state.onboardingSeen);
      }
      return;
    }
    if (session.user.id != state.userId) {
      await _restore(session.user);
    }
  }

  Future<void> _restore(User user) async {
    try {
      final profile = await ref.read(authServiceProvider).loadProfile(user);
      _applyRemoteProfile(profile);
      await ref.read(syncServiceProvider).refresh();
    } catch (_) {/* tetap pakai peran default */}
  }

  void _applyRemoteProfile(RemoteProfile p) {
    ref.read(appStoreProvider.notifier).updateProfile(
          p.role,
          (old) => old.copyWith(
            name: p.name.isEmpty ? null : p.name,
            email: p.email,
            phone: p.phone.isEmpty ? null : p.phone,
            city: p.city,
            address: p.address,
            bio: p.bio,
            points: p.points,
            householdSize: p.householdSize,
            verified: p.verified,
            avatarUrl: p.avatarUrl,
            avatarPath: p.avatarPath,
            clearAvatar: p.avatarUrl == null,
          ),
          sync: false,
        );
    state = state.copyWith(isLoggedIn: true, isDemo: false, role: p.role, userId: p.id);
    // Akun lama ikut terisi Display name & Phone di Supabase Auth saat masuk.
    _syncIdentity(p.name, p.phone);
  }

  /// Salin nama & no HP ke Display name & Phone Supabase Auth. Tidak memblokir alur;
  /// kegagalan diabaikan (profil di tabel `profiles` tetap jadi sumber utama).
  Future<String?> _syncIdentity(String name, String phone) async {
    if (name.trim().isEmpty && phone.trim().isEmpty) return null;
    try {
      return await ref.read(authServiceProvider).syncAuthIdentity(name: name, phone: phone);
    } catch (_) {
      return null;
    }
  }

  Future<void> completeOnboarding() async {
    await ref.read(sharedPreferencesProvider).setBool(_onboardingKey, true);
    state = state.copyWith(onboardingSeen: true);
  }

  /// Akun demo prototipe (hanya peran publik) → sesi lokal; selain itu → Supabase Auth.
  Future<AppRole> login(String email, String password) async {
    final demoRole = _demoRoleFor(email, password);
    if (demoRole != null) {
      loginDemo(demoRole);
      return demoRole;
    }
    final service = ref.read(authServiceProvider);
    if (!service.isAvailable) {
      throw const AuthFailure('Server belum tersedia. Periksa koneksi internet Anda lalu coba lagi.');
    }
    try {
      final profile = await service.signIn(email, password);
      _applyRemoteProfile(profile);
      await completeOnboarding();
      await ref.read(syncServiceProvider).refresh();
      return profile.role;
    } on AuthException catch (e) {
      throw AuthFailure(_translate(e.message));
    } catch (_) {
      throw const AuthFailure('Tidak dapat terhubung. Periksa koneksi internet Anda.');
    }
  }

  /// Masuk khusus Portal Admin (`/admin/login`). Memverifikasi peran `admin` dari
  /// `profiles.role` / `app_metadata` Supabase; akun biasa ditolak & langsung logout.
  Future<void> loginAdmin(String email, String password) async {
    final trimmedEmail = email.trim().toLowerCase();
    final service = ref.read(authServiceProvider);
    if (trimmedEmail == MockSeed.adminProfile.email.toLowerCase() &&
        password == MockSeed.demoPassword) {
      if (service.currentSession != null) {
        await service.signOut();
      }
      loginDemoAdmin();
      return;
    }
    if (!service.isAvailable) {
      throw const AuthFailure('Server belum tersedia. Periksa koneksi internet Anda lalu coba lagi.');
    }
    try {
      if (service.currentSession != null) {
        await service.signOut();
      }
      final profile = await service.signIn(email.trim(), password);
      if (profile.role != AppRole.admin) {
        await service.signOut();
        throw const AuthFailure('Akses ditolak. Akun ini bukan Administrator Shareasa.');
      }
      _applyRemoteProfile(profile);
      await completeOnboarding();
      await ref.read(syncServiceProvider).refresh();
    } on AuthFailure {
      rethrow;
    } on AuthException catch (e) {
      throw AuthFailure(_translate(e.message));
    } catch (_) {
      throw const AuthFailure('Tidak dapat terhubung. Periksa koneksi internet Anda.');
    }
  }

  void loginDemo(AppRole role) {
    final safeRole = role.isAdmin ? AppRole.donor : role;
    state = state.copyWith(isLoggedIn: true, isDemo: true, role: safeRole, onboardingSeen: true);
    ref.read(sharedPreferencesProvider).setBool(_onboardingKey, true);
  }

  void loginDemoAdmin() {
    state = state.copyWith(isLoggedIn: true, isDemo: true, role: AppRole.admin, onboardingSeen: true);
    ref.read(sharedPreferencesProvider).setBool(_onboardingKey, true);
  }

  AppRole? _demoRoleFor(String email, String password) {
    if (password != MockSeed.demoPassword) return null;
    for (final role in AppRole.publicRoles) {
      final profile = MockSeed.profiles[role];
      if (profile != null && profile.email.toLowerCase() == email.trim().toLowerCase()) return role;
    }
    return null;
  }

  bool _isDemoEmail(String email) {
    if (email.trim().toLowerCase() == MockSeed.adminProfile.email.toLowerCase()) return true;
    return _demoRoleFor(email, MockSeed.demoPassword) != null;
  }

  /// Daftar langkah 1 (AUTH-04): pastikan email belum dipakai akun lain, buat akun
  /// (nama, HP, peran & penanda pendaftaran di metadata), kirim kode OTP ke email itu,
  /// dan simpan isian form untuk halaman Verifikasi Email.
  ///
  /// Kode OTP hanya untuk email yang belum terdaftar: email yang sudah punya akun ditolak
  /// dengan [EmailAlreadyRegistered] sebelum ada email terkirim (RPC `email_terdaftar`).
  Future<void> startSignup(SignupForm form) async {
    if (_isDemoEmail(form.email)) {
      throw const AuthFailure('Email demo tidak bisa dipakai mendaftar. Gunakan email Anda sendiri.');
    }
    final service = ref.read(authServiceProvider);
    if (!service.isAvailable) {
      throw const AuthFailure('Server belum tersedia. Periksa koneksi internet Anda lalu coba lagi.');
    }
    try {
      // `null` = fungsi cek belum diterapkan; email lama tetap ditolak setelah kode cocok.
      if (await service.isEmailRegistered(form.email) == true) throw const EmailAlreadyRegistered();
      await service.sendSignupOtp(form.email, form.metadata);
    } on AuthFailure {
      rethrow;
    } on AuthException catch (e) {
      throw AuthFailure(_translate(e.message, e.code));
    } catch (_) {
      throw const AuthFailure('Tidak dapat terhubung. Periksa koneksi internet Anda.');
    }
    state = state.copyWith(pendingSignup: form);
  }

  /// Kirim ulang kode untuk pendaftaran yang sedang menunggu verifikasi.
  Future<void> resendSignupOtp() async {
    final form = state.pendingSignup;
    if (form == null) throw const AuthFailure('Data pendaftaran tidak ditemukan. Isi form lagi.');
    try {
      await ref.read(authServiceProvider).sendSignupOtp(form.email, form.metadata);
    } on AuthException catch (e) {
      throw AuthFailure(_translate(e.message, e.code));
    } catch (_) {
      throw const AuthFailure('Tidak dapat terhubung. Periksa koneksi internet Anda.');
    }
  }

  /// Daftar langkah 2 (AUTH-04b): cocokkan kode → simpan kata sandi → simpan data form
  /// ke profil → masuk ke beranda. Berikutnya pengguna masuk dengan email + kata sandi.
  ///
  /// Akun harus buatan pendaftaran ini, atau pendaftaran lama yang kodenya tidak pernah
  /// dimasukkan. Selain itu email milik akun lain: sesi ditutup, [EmailAlreadyRegistered].
  Future<({AppRole role, bool profileSaved})> verifySignupOtp(String code) async {
    final form = state.pendingSignup;
    if (form == null) throw const AuthFailure('Data pendaftaran tidak ditemukan. Isi form lagi.');
    final service = ref.read(authServiceProvider);
    if (!service.isAvailable) {
      throw const AuthFailure('Server belum tersedia. Periksa koneksi internet Anda lalu coba lagi.');
    }
    final RemoteProfile remote;
    try {
      remote = await service.verifyEmailOtp(form.email.trim(), code.trim());
    } on AuthException catch (e) {
      throw AuthFailure(_translate(e.message, e.code));
    } catch (_) {
      throw const AuthFailure('Tidak dapat terhubung. Periksa koneksi internet Anda.');
    }

    Future<void> closeSession() async {
      try {
        await service.signOut();
      } catch (_) {}
    }

    final unfinishedSignup = remote.signupId != null && !remote.signupDone;
    if (remote.signupId != form.signupId && !unfinishedSignup) {
      await closeSession();
      throw const EmailAlreadyRegistered();
    }
    try {
      await service.completeSignup(form.password);
    } on AuthException catch (e) {
      await closeSession(); // pendaftaran belum selesai → bisa diulang dengan email yang sama
      throw AuthFailure(_translate(e.message, e.code));
    } catch (_) {
      await closeSession();
      throw const AuthFailure('Tidak dapat terhubung. Periksa koneksi internet Anda.');
    }

    // Peran diisi server dari form saat akun dibuat (dikunci `protect_profile_fields`).
    final role = remote.role;
    final sameRole = role == form.role;
    final household = sameRole && role == AppRole.beneficiary ? form.householdSize : null;
    var profileSaved = true;
    try {
      await service.saveProfileDetails(
        remote.id,
        name: form.name,
        phone: form.phone,
        city: form.city,
        address: form.address,
        householdSize: household,
      );
    } catch (_) {
      profileSaved = false; // sesi tetap aktif; profil bisa dilengkapi dari menu Profil
    }
    // Display name & Phone di Supabase Auth (dashboard → Users).
    await _syncIdentity(form.name, form.phone);

    // Profil lokal dibuat baru dari form (tanpa sisa data contoh), id lokal dipertahankan.
    final store = ref.read(appStoreProvider.notifier);
    final localId = ref.read(appStoreProvider).profileOf(role).id;
    store.updateProfile(
      role,
      (_) => UserProfile(
        id: localId,
        role: role,
        name: form.name,
        email: remote.email.isEmpty ? form.email : remote.email,
        phone: form.phone,
        city: form.city,
        address: form.address,
        bio: remote.bio ?? '',
        points: remote.points ?? 0,
        verified: remote.verified ?? false,
        avatarUrl: remote.avatarUrl,
        avatarPath: remote.avatarPath,
        householdSize: household ?? remote.householdSize ?? 1,
        // Dipakai `ensureMyUmkm` saat baris toko dibuat (SyncService.refresh).
        storeName: sameRole && role == AppRole.umkm ? form.storeName : '',
        openHours: sameRole && role == AppRole.umkm ? form.openHours : '',
      ),
      sync: false,
    );
    state = state.copyWith(isLoggedIn: true, isDemo: false, role: role, userId: remote.id, clearPending: true);
    await completeOnboarding();
    await ref.read(syncServiceProvider).refresh();
    return (role: role, profileSaved: profileSaved);
  }

  /// Lupa kata sandi langkah 1 (AUTH-05): kirim kode pemulihan ke email.
  Future<void> resetPassword(String email) async {
    if (_isDemoEmail(email)) {
      throw const AuthFailure('Akun demo memakai kata sandi tetap (shareasa123), tidak perlu direset.');
    }
    final service = ref.read(authServiceProvider);
    if (!service.isAvailable) {
      throw const AuthFailure('Server belum tersedia. Coba lagi nanti.');
    }
    try {
      await service.sendPasswordReset(email.trim());
    } on AuthException catch (e) {
      throw AuthFailure(_translate(e.message, e.code));
    } catch (_) {
      throw const AuthFailure('Tidak dapat terhubung. Periksa koneksi internet Anda.');
    }
  }

  /// Lupa kata sandi langkah 2: cocokkan kode, simpan kata sandi baru. Setelah ini
  /// pengguna masuk lagi dengan email + kata sandi baru.
  Future<void> confirmPasswordReset(String email, String code, String newPassword) async {
    final service = ref.read(authServiceProvider);
    if (!service.isAvailable) {
      throw const AuthFailure('Server belum tersedia. Coba lagi nanti.');
    }
    try {
      await service.resetPasswordWithCode(email: email.trim(), code: code.trim(), newPassword: newPassword);
    } on AuthException catch (e) {
      throw AuthFailure(_translate(e.message, e.code));
    } catch (_) {
      throw const AuthFailure('Tidak dapat terhubung. Periksa koneksi internet Anda.');
    }
  }

  /// Setelah profil diubah (akun asli): simpan nama & HP ke `profiles` saat mode data
  /// contoh aktif (bila sinkronisasi penuh aktif, `AppStore.updateProfile` sudah
  /// menyimpannya), lalu perbarui Display name & Phone di Supabase Auth.
  Future<void> syncProfile(UserProfile p) async {
    final id = state.userId;
    if (state.isDemo || id == null) return;
    if (!ref.read(syncEnabledProvider)) {
      try {
        await ref.read(authServiceProvider).updateProfile(id: id, name: p.name, phone: p.phone);
      } catch (_) {/* profil lokal tetap tersimpan */}
    }
    await _syncIdentity(p.name, p.phone);
  }

  /// Ganti foto profil. Akun asli → diunggah ke Supabase Storage (`profile-pictures`) dan
  /// `profiles.avatar_url` / `avatar_path`; akun demo → hanya pratinjau lokal (tidak ke server).
  Future<void> changeAvatar(XFile file) async {
    final role = state.role;
    final store = ref.read(appStoreProvider.notifier);
    final service = ref.read(authServiceProvider);
    if (state.isDemo || !service.isAvailable) {
      store.updateProfile(role, (p) => p.copyWith(avatarUrl: file.path, avatarPath: file.path), sync: false);
      return;
    }
    try {
      final url = await service.uploadAvatar(file);
      store.updateProfile(role, (p) => p.copyWith(avatarUrl: url), sync: false);
    } on StorageException catch (e) {
      throw AuthFailure('Foto gagal diunggah: ${e.message}');
    } catch (_) {
      throw const AuthFailure('Foto gagal diunggah. Periksa koneksi internet Anda.');
    }
  }

  /// Hapus foto profil (kembali ke inisial nama).
  Future<void> removeAvatar() async {
    final role = state.role;
    final service = ref.read(authServiceProvider);
    if (!state.isDemo && service.isAvailable) {
      try {
        await service.removeAvatar();
      } catch (_) {
        throw const AuthFailure('Foto gagal dihapus. Periksa koneksi internet Anda.');
      }
    }
    ref.read(appStoreProvider.notifier).updateProfile(role, (p) => p.copyWith(clearAvatar: true), sync: false);
  }

  /// Ganti peran (hanya untuk sesi demo peran publik — tidak mencakup Admin).
  void switchDemoRole(AppRole role) {
    if (role.isAdmin) return;
    state = state.copyWith(role: role, isLoggedIn: true);
  }

  Future<void> logout() async {
    final wasDemo = state.isDemo;
    if (!wasDemo) {
      try {
        await ref.read(authServiceProvider).signOut();
      } catch (_) {}
      // Bersihkan data akun sebelumnya agar tidak terbawa saat masuk akun lain.
      ref.read(appStoreProvider.notifier).resetDemo();
      // resetDemo kembali ke data contoh → muat lagi katalog UMKM asli dari Supabase,
      // supaya daftar UMKM tidak hilang sampai aplikasi dibuka ulang.
      ref.read(syncServiceProvider).loadPublicCatalog();
    }
    state = AuthState(onboardingSeen: state.onboardingSeen);
  }

  static String _translate(String msg, [String? code]) {
    final m = msg.toLowerCase();
    // --- OTP email (kode galat: supabase.com/docs/guides/auth/debugging/error-codes)
    if (code == 'otp_disabled' || m.contains('signups not allowed for otp')) {
      return 'Email ini belum terdaftar di Shareasa. Daftar dulu lewat "Daftar Sekarang".';
    }
    if (code == 'otp_expired' || m.contains('expired or is invalid')) {
      return 'Kode OTP salah atau sudah kedaluwarsa. Periksa lagi atau minta kode baru.';
    }
    if (code == 'email_address_not_authorized' || m.contains('address not authorized')) {
      return 'Layanan email bawaan Supabase hanya mengirim ke email anggota tim proyek. '
          'Pakai email anggota tim atau pasang SMTP sendiri.';
    }
    final wait = RegExp(r'after (\d+) seconds?').firstMatch(m);
    if (wait != null) return 'Tunggu ${wait.group(1)} detik sebelum meminta kode baru.';
    if (code == 'over_email_send_rate_limit' || m.contains('email rate limit')) {
      return 'Batas pengiriman email tercapai. Coba lagi nanti.';
    }
    if (m.contains('error sending')) return 'Email gagal dikirim. Coba lagi beberapa saat.';
    // --- Kata sandi & pendaftaran
    if (m.contains('invalid login')) return 'Email atau kata sandi salah.';
    if (m.contains('email not confirmed')) return 'Email belum diverifikasi. Cek kotak masuk Anda.';
    if (m.contains('already registered')) return 'Email sudah terdaftar. Silakan masuk.';
    if (code == 'same_password' || m.contains('different from the old password')) {
      return 'Kata sandi baru harus berbeda dari kata sandi lama.';
    }
    if (m.contains('password')) return 'Kata sandi tidak memenuhi syarat (minimal 6 karakter).';
    if (m.contains('rate limit')) return 'Terlalu banyak percobaan. Coba lagi beberapa saat.';
    return msg;
  }
}
