import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Pemutar nada lonceng notifikasi Shareasa di dalam aplikasi (Web, Desktop, Android, iOS).
///
/// Aset `.wav` disiapkan di `assets/sounds/` (`notif_chime.wav` & `order_chime.wav`).
class NotificationSoundService {
  AudioPlayer? _player;

  AudioPlayer? _ensurePlayer() {
    if (_player != null) return _player;
    try {
      return _player = AudioPlayer()..setReleaseMode(ReleaseMode.stop);
    } catch (_) {
      return null;
    }
  }

  /// Nada lonceng arpeggio ceria untuk pesanan / donasi baru UMKM.
  Future<void> playOrder() => _playAsset('sounds/order_chime.wav');

  /// Nada lonceng lembut dua-nada untuk chat atau notifikasi umum.
  Future<void> playGeneral() => _playAsset('sounds/notif_chime.wav');

  /// Putar nada sesuai jenis peringatan.
  Future<void> playForKind(bool isOrder) => isOrder ? playOrder() : playGeneral();

  Future<void> _playAsset(String assetPath) async {
    final player = _ensurePlayer();
    if (player == null) return;
    try {
      await player.setVolume(0.85);
      await player.stop();
      await player.play(AssetSource(assetPath));
    } catch (_) {
      // Abaikan di lingkungan widget test / kebijakan autoplay browser.
    }
  }

  void dispose() {
    try {
      _player?.dispose();
    } catch (_) {}
    _player = null;
  }
}

final notificationSoundProvider = Provider<NotificationSoundService>((ref) {
  final service = NotificationSoundService();
  ref.onDispose(service.dispose);
  return service;
});
