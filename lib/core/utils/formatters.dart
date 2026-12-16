import 'package:intl/intl.dart';

final _rupiah = NumberFormat.decimalPattern('id_ID');

/// `Rp 18.000` — sama dengan `State.formatRupiah` di prototipe.
String formatRupiah(num amount) => 'Rp ${_rupiah.format(amount.round())}';

/// Format harga lintas mata uang (Global Reach: IDR, USD, SGD, MYR).
String formatCurrency(num idrAmount, [String currency = 'IDR']) {
  final code = currency.toUpperCase();
  return switch (code) {
    'USD' => '\$${(idrAmount / 15800).toStringAsFixed(2)}',
    'SGD' => 'S\$${(idrAmount / 11800).toStringAsFixed(2)}',
    'MYR' => 'RM ${(idrAmount / 3550).toStringAsFixed(2)}',
    _ => formatRupiah(idrAmount),
  };
}

/// Angka dengan pemisah ribuan Indonesia (`1.250`).
String formatNumber(num value) => _rupiah.format(value);

final _dateTime = DateFormat('d MMM yyyy, HH:mm', 'id_ID');
final _date = DateFormat('d MMM yyyy', 'id_ID');
final _time = DateFormat('HH:mm', 'id_ID');

String formatDateTime(DateTime d) => '${_dateTime.format(d)} WIB';
String formatDate(DateTime d) => _date.format(d);
String formatTime(DateTime d) => '${_time.format(d)} WIB';

/// Kebalikan [formatDateTime]/[formatDate]: `"29 Nov 2026, 08:45 WIB"` → DateTime.
/// Label relatif ("Baru saja", "5 mnt lalu", dsb.) dianggap waktu [now].
DateTime? parseDisplayDate(String text, {DateTime? now}) {
  final t = text.replaceAll('WIB', '').trim();
  if (t.isEmpty || t == '-') return null;
  for (final f in [_dateTime, _date]) {
    try {
      return f.parseLoose(t);
    } catch (_) {}
  }
  if (t.contains('lalu') || t.toLowerCase() == 'baru saja') return now ?? DateTime.now();
  return DateTime.tryParse(t);
}

/// Label waktu relatif singkat ("Baru saja", "12 mnt lalu", "5 hari lalu").
String formatRelative(DateTime d, {DateTime? now}) {
  final diff = (now ?? DateTime.now()).difference(d);
  if (diff.inMinutes < 1) return 'Baru saja';
  if (diff.inMinutes < 60) return '${diff.inMinutes} mnt lalu';
  if (diff.inHours < 24) return '${diff.inHours} jam lalu';
  if (diff.inDays < 30) return '${diff.inDays} hari lalu';
  return formatDate(d);
}

/// Inisial nama untuk avatar ("Nadia Kusuma" → "NK").
String initialsOf(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return 'S';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts[0][0] + parts[1][0]).toUpperCase();
}
