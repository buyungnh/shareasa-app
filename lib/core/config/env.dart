/// Konfigurasi lingkungan aplikasi.
///
/// Nilai bisa diganti saat build tanpa mengubah kode:
/// ```
/// flutter run --dart-define=SUPABASE_URL=https://xxx.supabase.co \
///             --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_xxx
/// ```
/// atau `--dart-define-from-file=env.json` (lihat `env.example.json`).
///
/// Nilai bawaan adalah project Supabase Shareasa. Publishable key memang
/// dirancang untuk aplikasi klien dan dilindungi RLS — JANGAN pernah menaruh
/// service-role key / secret key di sini.
abstract final class Env {
  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://obthnjnaaftzzrsywtqk.supabase.co',
  );

  static const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_SnCHTjSVwjS3VCo_38w0aw_ov6kfhau',
  );

  /// `false` → akun asli membaca & menulis data langsung ke Supabase (katalog UMKM,
  /// menu, donasi, permintaan, notifikasi, chat). Ubah ke `true` lewat
  /// `--dart-define=USE_MOCK_DATA=true` jika ingin memaksa mode mock offline.
  static const useMockData = bool.fromEnvironment('USE_MOCK_DATA', defaultValue: false);
}
