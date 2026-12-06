import 'dart:math';

/// Jarak garis lurus antara dua titik (km), rumus haversine.
/// Seperti aplikasi pesan-antar, ini perkiraan; jarak jalan biasanya sedikit lebih jauh.
double distanceKm(double lat1, double lng1, double lat2, double lng2) {
  const earthRadiusKm = 6371.0;
  double rad(double deg) => deg * pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLng = rad(lng2 - lng1);
  final a = sin(dLat / 2) * sin(dLat / 2) + cos(rad(lat1)) * cos(rad(lat2)) * sin(dLng / 2) * sin(dLng / 2);
  return earthRadiusKm * 2 * atan2(sqrt(a), sqrt(1 - a));
}

/// "850 m" di bawah 1 km, selebihnya "1,2 km" (desimal koma).
String formatDistance(double km) {
  if (km < 1) return '${(km * 1000 / 10).round() * 10} m';
  final text = km < 10 ? km.toStringAsFixed(1) : km.round().toString();
  return '${text.replaceAll('.', ',')} km';
}

/// Teks jarak opsional: `null` → tidak ditampilkan.
String? formatDistanceOrNull(double? km) => km == null ? null : formatDistance(km);
