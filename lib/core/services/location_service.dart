import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

/// Galat lokasi yang aman ditampilkan ke pengguna.
class LocationFailure implements Exception {
  const LocationFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Lokasi GPS perangkat/browser (geolocator). Dipakai untuk jarak ke UMKM dan untuk
/// menyimpan lokasi toko penjual. Selalu minta izin dulu; tidak pernah menebak lokasi.
class LocationService {
  Future<({double lat, double lng})> current() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const LocationFailure('Layanan lokasi (GPS) di perangkat ini mati. Nyalakan dulu.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        throw const LocationFailure('Izin lokasi tidak diberikan.');
      }
      if (permission == LocationPermission.deniedForever) {
        throw const LocationFailure('Izin lokasi diblokir. Izinkan lewat pengaturan situs/aplikasi.');
      }
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)),
      );
      return (lat: p.latitude, lng: p.longitude);
    } on LocationFailure {
      rethrow;
    } catch (_) {
      throw const LocationFailure('Lokasi tidak bisa diambil. Coba lagi di tempat terbuka.');
    }
  }
}

final locationServiceProvider = Provider<LocationService>((ref) => LocationService());
