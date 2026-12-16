import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/env.dart';
import '../../core/services/providers.dart';
import '../../features/auth/state/auth_controller.dart';
import '../models/models.dart';
import '../state/app_store.dart';
import 'supabase_repository.dart';

final supabaseRepositoryProvider = Provider<SupabaseRepository?>((ref) {
  final c = ref.watch(supabaseClientProvider);
  return c == null ? null : SupabaseRepository(c);
});

/// `true` bila data dibaca/ditulis ke Supabase (akun asli + `USE_MOCK_DATA=false`).
final syncEnabledProvider = Provider<bool>((ref) {
  if (Env.useMockData) return false;
  final auth = ref.watch(authControllerProvider);
  final client = ref.watch(supabaseClientProvider);
  return auth.isLoggedIn &&
      !auth.isDemo &&
      client?.auth.currentSession != null &&
      ref.watch(supabaseRepositoryProvider) != null;
});

/// Pesan galat sinkronisasi terakhir (ditampilkan sebagai snackbar global).
final syncErrorProvider = NotifierProvider<SyncErrorNotifier, String?>(SyncErrorNotifier.new);

class SyncErrorNotifier extends Notifier<String?> {
  @override
  String? build() => null;
  void report(String message) => state = message;
  void clear() => state = null;
}

final syncServiceProvider = Provider<SyncService>(SyncService.new);

/// Memuat katalog UMKM & menu publik dari Supabase sekali saat aplikasi dibuka
/// (tidak jalan di widget test karena `supabaseRepositoryProvider == null`).
final publicCatalogBootstrapProvider = Provider<void>((ref) {
  final repo = ref.watch(supabaseRepositoryProvider);
  if (repo == null) return;
  Future.microtask(() => ref.read(syncServiceProvider).loadPublicCatalog());
});

/// Antrean operasi tulis ke Supabase. Perubahan sudah tampil di aplikasi lebih dulu
/// (optimistic); bila server menolak, pesan galat ditampilkan & data dimuat ulang.
class SyncService {
  SyncService(this._ref);

  final Ref _ref;
  Future<void> _queue = Future.value();

  bool get enabled => _ref.read(syncEnabledProvider);
  SupabaseRepository? get _repo => _ref.read(supabaseRepositoryProvider);

  bool _isSessionAligned() {
    final auth = _ref.read(authControllerProvider);
    final client = _ref.read(supabaseClientProvider);
    if (!auth.isLoggedIn || auth.isDemo || client == null) return false;
    final currentUid = client.auth.currentUser?.id;
    return currentUid != null && currentUid == auth.userId;
  }

  void push(String label, Future<void> Function(SupabaseRepository repo) op, {bool refreshAfter = true}) {
    final repo = _repo;
    if (!enabled || repo == null) return;
    _queue = _queue.then((_) async {
      if (!_isSessionAligned()) {
        _ref.read(syncErrorProvider.notifier).report('Sesi akun berubah di tab lain. Memuat ulang akun aktif...');
        await _ref.read(authControllerProvider.notifier).reconcileActiveSession();
        return;
      }
      try {
        await op(repo);
        if (refreshAfter) await _load(repo);
      } catch (e) {
        _ref.read(syncErrorProvider.notifier).report('$label gagal disimpan: ${_message(e)}');
        try {
          await _load(repo);
        } catch (_) {}
      }
    });
  }

  /// Muat katalog UMKM & produk publik dari Supabase (tanpa perlu menunggu login penuh).
  Future<void> loadPublicCatalog() async {
    final repo = _repo;
    if (repo == null) return;
    try {
      final catalog = await repo.loadPublicCatalog();
      _ref.read(appStoreProvider.notifier).mergeRemoteCatalog(
            catalog.umkms,
            catalog.products,
            vouchers: catalog.vouchers,
            reviews: catalog.reviews,
            posts: catalog.posts,
          );
    } catch (_) {
      // Abaikan jika offline; data lokal tetap bisa dipakai.
    }
  }

  /// Muat ulang seluruh data pengguna dari server.
  Future<void> refresh() async {
    final repo = _repo;
    if (!enabled || repo == null) return;
    if (!_isSessionAligned()) {
      await _ref.read(authControllerProvider.notifier).reconcileActiveSession();
      return;
    }
    try {
      final auth = _ref.read(authControllerProvider);
      if (auth.role == AppRole.umkm) {
        await repo.ensureMyUmkm(_ref.read(appStoreProvider).profileOf(AppRole.umkm));
      }
      await _load(repo);
    } catch (e) {
      _ref.read(syncErrorProvider.notifier).report('Gagal memuat data: ${_message(e)}');
    }
  }

  Future<void> _load(SupabaseRepository repo) async {
    final role = _ref.read(authControllerProvider).role;
    final snap = await repo.loadAll(role);
    _ref.read(appStoreProvider.notifier).applyRemote(snap, role);
  }

  /// Muat ulang daftar percakapan 3 pihak saja (dipanggil saat event Realtime `chats`/`chat_messages`).
  Future<void> refreshChatsOnly() async {
    final repo = _repo;
    if (!enabled || repo == null) return;
    try {
      final role = _ref.read(authControllerProvider).role;
      final donations = _ref.read(appStoreProvider).donations;
      final chats = await repo.loadChats(role, donations: donations);
      _ref.read(appStoreProvider.notifier).mergeRemoteChats(chats);
    } catch (_) {}
  }

  static String _message(Object e) => switch (e) {
        PostgrestException(:final message) => message,
        StorageException(:final message) => message,
        AuthException(:final message) => message,
        _ => 'periksa koneksi internet.',
      };
}
