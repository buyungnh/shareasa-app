import '../models/models.dart';

/// Koordinat toko 47 vendor Direktori Surabaya, **diisi tim dari Google Maps**
/// (klik kanan titik toko → salin angka "-7.xxxxx, 112.xxxxx").
///
/// Dokumen tim (PDF) belum mencantumkan koordinat vendor, jadi daftar ini sengaja
/// dibiarkan kosong sampai tim mengisinya: vendor tanpa koordinat tampil tanpa jarak.
/// Templat isian: docs/vendor_koordinat.csv (id, nama, kategori, latitude, longitude).
const vendorCoordinates = <String, ({double lat, double lng})>{
  // Contoh format (hapus tanda komentar setelah diisi):
  // 'k1': (lat: -7.250000, lng: 112.750000),
};

extension DirectoryVendorLocation on DirectoryVendor {
  /// Koordinat toko dari isian tim; `null` bila belum diisi.
  ({double lat, double lng})? get location => vendorCoordinates[id];
}
