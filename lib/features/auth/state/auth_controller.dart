import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/providers.dart';
import '../../../shared/data/mock_seed.dart';
import '../../../shared/models/models.dart';
import '../../../shared/data/sync_service.dart';
import '../../../shared/state/app_store.dart';
import '../services/auth_service.dart';

/// Data pendaftaran sementara (AUTH-04 → AUTH-06 → AUTH-07).
class PendingUser {
  const PendingUser({
    required this.name,
    required this.email,
    required this.phone,
    required this.password,
  });
  final String name;
  final String email;
  final String phone;
  final String password;
}

class AuthState {
  const AuthState({
    this.isLoggedIn = false,
    this.role = AppRole.donor,
    this.isDemo = false,
    this.onboardingSeen = false,
    this.userId,
    this.pendingUser,
  });

  final bool isLoggedIn;
  final AppRole role;

  /// Sesi demo lokal (tombol "Masuk Cepat Demo") — tanpa akun Supabase.
  final bool isDemo;
  final bool onboardingSeen;
  final String? userId;
  final PendingUser? pendingUser;

  AuthState copyWith({
    bool? isLoggedIn,
    AppRole? role,
    bool? isDemo,
    bool? onboardingSeen,
    String? userId,
    PendingUser? pendingUser,
    bool clearPending = false,
  }) =>
      AuthState(
        isLoggedIn: isLoggedIn ?? this.isLoggedIn,
        role: role ?? this.role,
        isDemo: isDemo ?? this.isDemo,
        onboardingSeen: onboardingSeen ?? this.onboardingSeen,
        userId: userId ?? this.userId,
        pendingUser: clearPending ? null : (pendingUser ?? this.pendingUser),
      );
}

/// Galat yang aman ditampilkan ke pengguna.
class AuthFailure implements Exception {
  const AuthFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);

class AuthController extends Notifier<AuthState> {
  static const _onboardingKey = 'shareasa_onboarding_seen';

  @override
  AuthState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final seen = prefs.getBool(_onboardingKey) ?? false;
    final session = ref.read(authServiceProvider).currentSession;
    if (session != null) {
      // Sesi Supabase lama: peran dimuat di belakang layar.
      Future.microtask(() => _restore(session.user));
      return AuthState(isLoggedIn: true, onboardingSeen: seen, userId: session.user.id);
    }
    return AuthState(onboardingSeen: seen);
  }

  Future<void> _restore(User user) async {
    try {
      final profile = await ref.read(authServiceProvider).loadProfile(user);
      _applyRemoteProfile(profile);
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
          ),
          sync: false,
        );
    state = state.copyWith(isLoggedIn: true, isDemo: false, role: p.role, userId: p.id);
    // Muat data dari Supabase bila mode data server aktif (USE_MOCK_DATA=false).
    ref.read(syncServiceProvider).refresh();
  }

  Future<void> completeOnboarding() async {
    await ref.read(sharedPreferencesProvider).setBool(_onboardingKey, true);
    state = state.copyWith(onboardingSeen: true);
  }

  /// Akun demo prototipe → sesi lokal; selain itu → Supabase Auth.
  Future<AppRole> login(String email, String password) async {
    final demoRole = _demoRoleFor(email, password);
    if (demoRole != null) {
      loginDemo(demoRole);
      return demoRole;
    }
    final service = ref.read(authServiceProvider);
    if (!service.isAvailable) {
      throw const AuthFailure('Server belum tersedia. Gunakan tombol Masuk Cepat Demo.');
    }
    try {
      final profile = await service.signIn(email, password);
      _applyRemoteProfile(profile);
      await completeOnboarding();
      return profile.role;
    } on AuthException catch (e) {
      throw AuthFailure(_translate(e.message));
    } catch (_) {
      throw const AuthFailure('Tidak dapat terhubung. Periksa koneksi internet Anda.');
    }
  }

  void loginDemo(AppRole role) {
    state = state.copyWith(isLoggedIn: true, isDemo: true, role: role, onboardingSeen: true);
    ref.read(sharedPreferencesProvider).setBool(_onboardingKey, true);
  }

  AppRole? _demoRoleFor(String email, String password) {
    if (password != MockSeed.demoPassword) return null;
    for (final entry in MockSeed.profiles.entries) {
      if (entry.value.email.toLowerCase() == email.trim().toLowerCase()) return entry.key;
    }
    return null;
  }

  void savePendingUser(PendingUser user) => state = state.copyWith(pendingUser: user);

  void chooseRole(AppRole role) => state = state.copyWith(role: role);

  /// AUTH-07: membuat akun Supabase dengan peran terpilih, lalu menyimpan profil.
  /// Mengembalikan `true` bila langsung masuk, `false` bila perlu verifikasi email.
  Future<bool> finishRegistration(UserProfile Function(UserProfile base) fill) async {
    final pending = state.pendingUser;
    final role = state.role;
    final store = ref.read(appStoreProvider.notifier);

    if (pending == null) {
      // Masuk dari demo/role switch tanpa data daftar → hanya simpan profil lokal.
      store.updateProfile(role, fill);
      state = state.copyWith(isLoggedIn: true);
      return true;
    }

    final service = ref.read(authServiceProvider);
    final filled = fill(store.state.profileOf(role).copyWith(email: pending.email));
    if (!service.isAvailable) {
      throw const AuthFailure('Server belum tersedia. Coba lagi nanti.');
    }
    try {
      final res = await service.signUp(
        email: pending.email,
        password: pending.password,
        name: filled.name,
        phone: filled.phone,
        role: role,
      );
      if (res.needsEmailConfirmation) {
        state = state.copyWith(clearPending: true);
        return false;
      }
      state = state.copyWith(
        isLoggedIn: true,
        isDemo: false,
        userId: res.userId,
        clearPending: true,
      );
      // Setelah sesi aktif: simpan kota/alamat/dll. lalu muat data server (bila aktif).
      store.updateProfile(role, (_) => filled);
      await completeOnboarding();
      ref.read(syncServiceProvider).refresh();
      return true;
    } on AuthException catch (e) {
      throw AuthFailure(_translate(e.message));
    } catch (e) {
      if (e is AuthFailure) rethrow;
      throw const AuthFailure('Pendaftaran gagal. Periksa koneksi internet Anda.');
    }
  }

  Future<void> resetPassword(String email) async {
    if (_demoRoleFor(email, MockSeed.demoPassword) != null) return; // akun demo: simulasi
    final service = ref.read(authServiceProvider);
    if (!service.isAvailable) return;
    try {
      await service.sendPasswordReset(email);
    } on AuthException catch (e) {
      throw AuthFailure(_translate(e.message));
    }
  }

  /// Simpan nama & HP ke Supabase untuk akun asli saat mode data contoh aktif.
  /// (Bila sinkronisasi penuh aktif, `AppStore.updateProfile` sudah menyimpannya.)
  Future<void> syncProfile(UserProfile p) async {
    final id = state.userId;
    if (state.isDemo || id == null || ref.read(syncEnabledProvider)) return;
    try {
      await ref.read(authServiceProvider).updateProfile(id: id, name: p.name, phone: p.phone);
    } catch (_) {/* profil lokal tetap tersimpan */}
  }

  /// Ganti peran (hanya untuk sesi demo — sesuai tombol "Ganti Peran Demo").
  void switchDemoRole(AppRole role) => state = state.copyWith(role: role, isLoggedIn: true);

  Future<void> logout() async {
    if (!state.isDemo) {
      try {
        await ref.read(authServiceProvider).signOut();
      } catch (_) {}
    }
    state = AuthState(onboardingSeen: state.onboardingSeen);
  }

  static String _translate(String msg) {
    final m = msg.toLowerCase();
    if (m.contains('invalid login')) return 'Email atau kata sandi salah.';
    if (m.contains('email not confirmed')) return 'Email belum diverifikasi. Cek kotak masuk Anda.';
    if (m.contains('already registered')) return 'Email sudah terdaftar. Silakan masuk.';
    if (m.contains('password')) return 'Kata sandi tidak memenuhi syarat (minimal 6 karakter).';
    if (m.contains('rate limit')) return 'Terlalu banyak percobaan. Coba lagi beberapa saat.';
    return msg;
  }
}
