import 'package:flutter_test/flutter_test.dart';
import 'package:shareasa_app/shared/models/models.dart';
import 'package:shareasa_app/shared/state/app_store.dart';

void main() {
  group('Tarif ongkir (ditetapkan pemilik aplikasi)', () {
    test('GoSend: ≤ 2 km & ≤ 5 kg → hanya tarif dasar + layanan', () {
      final q = ShippingTariff.gosend.quote(distanceKm: 1.8, weightGrams: 5000);
      expect((q.extraKm, q.extraKg), (0, 0));
      expect(q.shippingFee, 15000);
      expect(q.serviceFee, 2000);
      expect(q.total, 17000);
      expect(q.outOfRange, isFalse);
    });

    test('GoSend: sisa km & kelebihan kg dibulatkan ke atas', () {
      // 5,3 km → 3,3 km lebih → 4 km × 3.500; 7,2 kg → 2,2 kg lebih → 3 kg × 1.500
      final q = ShippingTariff.gosend.quote(distanceKm: 5.3, weightGrams: 7200);
      expect((q.extraKm, q.extraKg), (4, 3));
      expect(q.shippingFee, 15000 + 4 * 3500 + 3 * 1500);
      expect(q.total, 15000 + 14000 + 4500 + 2000);
    });

    test('Diantar Vendor: tarif sendiri & batas 7 km', () {
      final q = ShippingTariff.vendor.quote(distanceKm: 4, weightGrams: 6000);
      expect(q.shippingFee, 10000 + 2 * 2500 + 1 * 1000);
      expect(q.serviceFee, 1000);
      expect(ShippingTariff.vendor.quote(distanceKm: 7, weightGrams: 0).outOfRange, isFalse);
      expect(ShippingTariff.vendor.quote(distanceKm: 7.1, weightGrams: 0).outOfRange, isTrue);
      expect(ShippingTariff.gosend.quote(distanceKm: 15.1, weightGrams: 0).outOfRange, isTrue);
    });

    test('Id kurir lama dialihkan ke GoSend; hanya 2 pilihan kurir', () {
      expect(ShippingTariff.byId('jne').id, 'gosend');
      expect(CourierOption.options.map((c) => c.id), ['gosend', 'vendor']);
    });
  });

  group('Ongkir di keranjang', () {
    test('Satu toko = satu pesanan; tanpa titik tujuan → belum bisa dihitung', () {
      final data = AppData.seed();
      final food = data.products.first;
      final items = [CartItem(productId: food.id, portions: 2)];

      final noDest = data.shipmentsFor(items, courierId: 'gosend', targetRecipientId: '');
      expect(noDest.single.ready, isFalse);
      expect(noDest.single.problem, contains('lokasi'));

      final umkm = data.umkmById(food.umkmId)!;
      final here = data.withUserLocation(umkm.lat!, umkm.lng!);
      final g = here.shipmentsFor(items, courierId: 'vendor', targetRecipientId: '').single;
      expect(g.ready, isTrue);
      expect(g.weightGrams, food.weightGrams * 2);
      expect((g.shippingFee, g.serviceFee), (10000, 1000));
    });
  });
}
