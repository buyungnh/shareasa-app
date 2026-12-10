import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shareasa_app/features/beneficiary/pages/beneficiary_catalog_pages.dart';
import 'package:shareasa_app/shared/models/models.dart';
import 'package:shareasa_app/shared/state/app_store.dart';

import 'helpers.dart';

void main() {
  testWidgets('Penerima: dasbor menampilkan permintaan aktif milik sendiri', (tester) async {
    await loginAs(tester, AppRole.beneficiary);
    expect(find.text('Halo, Hendra'), findsOneWidget);
    expect(find.text('Permintaan Aktif Anda'), findsOneWidget);
    // Permintaan Ibu Aminah (orang lain) tidak tampil.
    expect(find.textContaining('Bubur Ayam Hangat Spesial (2 porsi)'), findsNothing);
  });

  testWidgets('Penerima: ajukan permintaan → stok berkurang, kode SHR & notifikasi UMKM', (tester) async {
    final c = await loginAs(tester, AppRole.beneficiary);
    final stockBefore = c.read(appStoreProvider).foodById('food-02')!.stockAvailable;
    await goTo(tester, c, '/beneficiary/food/food-02', push: true);
    await tapText(tester, 'Ajukan Permintaan Makanan');
    expect(find.text('Maksimal 3 porsi agar merata'), findsOneWidget);

    // Klik + tiga kali: dibatasi maksimal 3 porsi.
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byIcon(Icons.add_rounded).first);
      await settle(tester);
    }
    expect(c.read(appStoreProvider).requestDraft.portions, 3);

    await tapText(tester, 'Tinjau Ringkasan Permintaan');
    await tapText(tester, 'Kirim Permintaan Makanan');

    final data = c.read(appStoreProvider);
    final req = data.requests.first;
    expect(req.portions, 3);
    expect(req.pickupCode, matches(RegExp(r'^SHR-\d{4}$')));
    expect(data.foodById('food-02')!.stockAvailable, stockBefore - 3);
    expect(data.notifications.first.role, AppRole.umkm);
    expect(find.text('Permintaan Berhasil Diajukan'), findsOneWidget);
    expect(find.text(req.pickupCode), findsOneWidget);
  });

  testWidgets('Penerima: konfirmasi makanan sudah diterima', (tester) async {
    final c = await loginAs(tester, AppRole.beneficiary);
    await goTo(tester, c, '/beneficiary/request/REQ-2026-205/pickup', push: true);
    expect(find.text('SHR-8492'), findsOneWidget);
    await tapText(tester, 'Konfirmasi Makanan Sudah Diterima');
    await tapText(tester, 'Ya, Sudah Diterima');
    expect(c.read(appStoreProvider).requestById('REQ-2026-205')!.status, RequestStatus.received);
    expect(find.text('Permintaan & Riwayat'), findsOneWidget);
  });

  test('Filter penerima: kategori, diet, jarak & urutan', () {
    final data = AppData.seed();
    // Katalog contoh kini berisi 15+ produk (lihat ecommerce_and_admin_test).
    final all = filterBeneficiaryFoods(data, const BeneficiaryFilters());
    expect(all.length, greaterThanOrEqualTo(15));
    final veg = filterBeneficiaryFoods(data, const BeneficiaryFilters(dietary: 'Vegetarian'));
    expect(veg.every((p) => p.dietary == 'Vegetarian'), isTrue);
    expect(veg.map((p) => p.id), containsAll(['food-02', 'food-04']));
    // Tanpa lokasi pengguna: jarak belum diketahui → filter jarak tidak menyembunyikan apa pun.
    expect(filterBeneficiaryFoods(data, const BeneficiaryFilters(maxDistance: 1)).length, all.length);
    // Dengan lokasi GPS dekat toko umkm-01 (Rungkut), hanya toko itu yang ≤ 1 km.
    final near = data.withUserLocation(-7.3210, 112.7750);
    expect(filterBeneficiaryFoods(near, const BeneficiaryFilters(maxDistance: 1)).map((p) => p.umkmId).toSet(), {'umkm-01'});
    expect(filterBeneficiaryFoods(near, const BeneficiaryFilters(sortBy: 'nearest')).first.umkmId, 'umkm-01');
    final byStock = filterBeneficiaryFoods(data, const BeneficiaryFilters(sortBy: 'stock'));
    for (var i = 1; i < byStock.length; i++) {
      expect(byStock[i].stockAvailable, lessThanOrEqualTo(byStock[i - 1].stockAvailable));
    }
    expect(const BeneficiaryFilters(category: 'Sarapan', maxDistance: 3).activeCount, 2);
  });
}
