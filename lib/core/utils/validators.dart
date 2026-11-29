/// Aturan validasi — mengikuti `js/validation.js` dan `docs/interaction-specification.md`.
///
/// Setiap fungsi mengembalikan `null` jika valid, atau pesan galat.
typedef Validator = String? Function(String? value);

abstract final class Validators {
  static final _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static final _phone = RegExp(r'^[0-9+\-\s]{9,16}$');

  static Validator required([String? msg]) =>
      (v) => (v == null || v.trim().isEmpty) ? (msg ?? 'Wajib diisi.') : null;

  static Validator email([String? msg]) =>
      (v) => _email.hasMatch((v ?? '').trim()) ? null : (msg ?? 'Format email tidak valid.');

  static Validator phone([String? msg]) => (v) =>
      _phone.hasMatch((v ?? '').trim()) ? null : (msg ?? 'Nomor telepon minimal 9 digit angka.');

  static Validator minLength(int min, [String? msg]) =>
      (v) => (v ?? '').trim().length >= min ? null : (msg ?? 'Minimal $min karakter.');

  static Validator minNumber(num min, [String? msg]) => (v) {
        final n = num.tryParse((v ?? '').replaceAll('.', '').trim());
        return (n != null && n >= min) ? null : (msg ?? 'Nilai minimal $min.');
      };

  static Validator maxNumber(num max, [String? msg]) => (v) {
        final n = num.tryParse((v ?? '').replaceAll('.', '').trim());
        return (n != null && n <= max) ? null : (msg ?? 'Nilai maksimal $max.');
      };

  static Validator matches(String Function() other, [String? msg]) =>
      (v) => v == other() ? null : (msg ?? 'Konfirmasi kata sandi tidak cocok.');

  /// Menggabungkan beberapa aturan — berhenti di galat pertama (seperti prototipe).
  static Validator all(List<Validator> rules) => (v) {
        for (final r in rules) {
          final e = r(v);
          if (e != null) return e;
        }
        return null;
      };
}
