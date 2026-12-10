import 'dart:math' as math;

/// Tarif ongkir Shareasa (ditetapkan pemilik aplikasi, 10 Des 2026).
///
/// Ongkir = tarif dasar (s.d. [baseKm] km pertama)
///        + [perKm] × sisa jarak (dibulatkan ke atas per km)
///        + [perKg] × kelebihan berat di atas [freeKg] (dibulatkan ke atas per kg).
/// Ditambah [serviceFee] (biaya layanan Shareasa) satu kali per pesanan / per toko.
///
/// Jarak dihitung garis lurus dari titik toko UMKM ke titik tujuan (estimasi; bukan
/// rute jalan). Ongkir GoSend adalah **estimasi** — belum tersambung ke API GoSend.
class ShippingTariff {
  const ShippingTariff({
    required this.id,
    required this.name,
    required this.description,
    required this.baseFee,
    required this.perKm,
    required this.perKg,
    required this.serviceFee,
    required this.maxKm,
    this.baseKm = 2,
    this.freeKg = 5,
  });

  final String id;
  final String name;
  final String description;
  final int baseFee;
  final double baseKm;
  final int perKm;
  final double freeKg;
  final int perKg;
  final int serviceFee;
  final double maxKm;

  static const gosend = ShippingTariff(
    id: 'gosend',
    name: 'GoSend (Estimasi)',
    description: 'Kurir instan GoSend · maks. 15 km',
    baseFee: 15000,
    perKm: 3500,
    perKg: 1500,
    serviceFee: 2000,
    maxKm: 15,
  );

  static const vendor = ShippingTariff(
    id: 'vendor',
    name: 'Diantar Vendor',
    description: 'Diantar sendiri oleh mitra UMKM · maks. 7 km',
    baseFee: 10000,
    perKm: 2500,
    perKg: 1000,
    serviceFee: 1000,
    maxKm: 7,
  );

  static const all = [gosend, vendor];

  /// Tarif berdasarkan id; id lama (relawan/JNE/dll.) dialihkan ke GoSend.
  static ShippingTariff byId(String id) => all.where((t) => t.id == id).firstOrNull ?? gosend;

  /// Hitung ongkir untuk [distanceKm] & total berat [weightGrams].
  ShippingQuote quote({required double distanceKm, required int weightGrams}) {
    final extraKm = math.max(0, (distanceKm - baseKm - 1e-9).ceil());
    final weightKg = weightGrams / 1000;
    final extraKg = math.max(0, (weightKg - freeKg - 1e-9).ceil());
    final distanceFee = extraKm * perKm;
    final weightFee = extraKg * perKg;
    return ShippingQuote(
      tariff: this,
      distanceKm: distanceKm,
      weightGrams: weightGrams,
      extraKm: extraKm,
      extraKg: extraKg,
      shippingFee: baseFee + distanceFee + weightFee,
      distanceFee: distanceFee,
      weightFee: weightFee,
      serviceFee: serviceFee,
      outOfRange: distanceKm > maxKm,
    );
  }
}

/// Hasil hitung ongkir satu pesanan (satu toko UMKM).
class ShippingQuote {
  const ShippingQuote({
    required this.tariff,
    required this.distanceKm,
    required this.weightGrams,
    required this.extraKm,
    required this.extraKg,
    required this.shippingFee,
    required this.distanceFee,
    required this.weightFee,
    required this.serviceFee,
    required this.outOfRange,
  });

  final ShippingTariff tariff;
  final double distanceKm;
  final int weightGrams;
  final int extraKm;
  final int extraKg;

  /// Ongkir (tarif dasar + jarak + berat), tanpa biaya layanan.
  final int shippingFee;
  final int distanceFee;
  final int weightFee;

  /// Biaya layanan Shareasa per pesanan.
  final int serviceFee;

  /// Jarak melebihi batas antar kurir ini → tidak bisa dipilih.
  final bool outOfRange;

  int get total => shippingFee + serviceFee;

  String get weightLabel {
    final kg = weightGrams / 1000;
    return '${kg.toStringAsFixed(kg >= 10 || kg == kg.roundToDouble() ? 0 : 1).replaceAll('.', ',')} kg';
  }
}
