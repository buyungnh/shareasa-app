/// Direktori lembaga penerima & vendor UMKM (data contoh Surabaya dari dokumen tim).
///
/// Data ini statis di aplikasi: dipakai sebagai daftar tujuan penyaluran dan
/// saran vendor terdekat. Vendor di sini **belum** otomatis menjadi mitra
/// Shareasa (belum punya akun & produk di aplikasi).
library;

enum VendorCategory {
  katering('Katering nasi kotak', 'Katering'),
  sembako('Beras & sembako', 'Sembako'),
  kurma('Kurma', 'Kurma'),
  atk('Alat tulis sekolah', 'Alat Tulis'),
  konveksi('Konveksi & seragam', 'Seragam');

  const VendorCategory(this.label, this.shortLabel);
  final String label;
  final String shortLabel;
}

enum RecipientKind {
  pantiAsuhan('Panti asuhan', 'Fidyah (makanan siap santap), sembako, alat tulis, seragam'),
  pantiWerdha('Panti werdha (jompo)', 'Fidyah (makanan siap santap), sembako, takjil kurma'),
  rusunawa('Rusunawa (proksi desil 1)', 'Fidyah (makanan siap santap), sembako, takjil kurma');

  const RecipientKind(this.label, this.suitableAid);
  final String label;

  /// Kolom "Bantuan yang cocok" di dokumen tim.
  final String suitableAid;
}

class DirectoryVendor {
  const DirectoryVendor(this.id, this.name, this.category);

  final String id;
  final String name;
  final VendorCategory category;
}

/// Vendor terdekat untuk satu kategori, dengan perkiraan jarak jalan (km).
class NearestVendor {
  const NearestVendor(this.vendorId, this.roadKm);

  final String vendorId;
  final double roadKm;
}

class RecipientInstitution {
  const RecipientInstitution(
    this.id,
    this.name,
    this.kind,
    this.district,
    this.region,
    this.address,
    this.phone,
    this.lat,
    this.lng,
    this.nearest,
  );

  final String id;
  final String name;
  final RecipientKind kind;

  /// Kecamatan.
  final String district;

  /// Wilayah kota: Barat, Pusat, Selatan, Timur, Utara.
  final String region;
  final String address;

  /// Kosong bila nomor tidak tersedia di sumber.
  final String phone;
  final double lat;
  final double lng;

  /// Vendor terdekat per kategori (urutan: katering, sembako, kurma, alat tulis, seragam).
  final List<NearestVendor> nearest;

  String get regionLabel => 'Surabaya $region';
  String get coords => '${lat.toStringAsFixed(6)}, ${lng.toStringAsFixed(6)}';
}

/// Contoh produk per kategori vendor (tabel "Contoh Produk" dokumen tim).
class DirectoryProductExample {
  const DirectoryProductExample({
    required this.name,
    required this.feature,
    required this.category,
    required this.contents,
    this.price,
    this.basis = '',
  });

  final String name;
  final String feature;
  final VendorCategory category;
  final String contents;

  /// `null` = harga belum ada ("cek ke vendor").
  final int? price;
  final String basis;
}
