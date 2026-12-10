import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shareasa_app/core/routing/app_router.dart';
import 'package:shareasa_app/features/directory/pages/directory_pages.dart';
import 'package:shareasa_app/shared/data/supabase_mappers.dart';
import 'package:shareasa_app/shared/data/surabaya_directory.dart';
import 'package:shareasa_app/shared/models/models.dart';
import 'package:shareasa_app/shared/state/app_store.dart';

import 'helpers.dart';

void main() {
  group('Data direktori Surabaya (dokumen tim)', () {
    test('jumlah lembaga & vendor sesuai dokumen', () {
      expect(SurabayaDirectory.recipients.length, 57);
      expect(SurabayaDirectory.vendors.length, 47);
      int count(VendorCategory c) => SurabayaDirectory.vendors.where((v) => v.category == c).length;
      expect(count(VendorCategory.katering), 10);
      expect(count(VendorCategory.sembako), 16);
      expect(count(VendorCategory.kurma), 5);
      expect(count(VendorCategory.atk), 6);
      expect(count(VendorCategory.konveksi), 10);
      int kind(RecipientKind k) => SurabayaDirectory.recipients.where((r) => r.kind == k).length;
      expect(kind(RecipientKind.pantiAsuhan), 36);
      expect(kind(RecipientKind.pantiWerdha), 6);
      expect(kind(RecipientKind.rusunawa), 15);
    });

    test('id unik dan setiap vendor terdekat merujuk vendor yang ada, satu per kategori', () {
      expect(SurabayaDirectory.recipients.map((r) => r.id).toSet().length, 57);
      expect(SurabayaDirectory.recipients.map((r) => r.name).toSet().length, 57);
      expect(SurabayaDirectory.vendors.map((v) => v.id).toSet().length, 47);
      for (final r in SurabayaDirectory.recipients) {
        expect(r.nearest.length, 5, reason: r.name);
        final cats = [for (final n in r.nearest) SurabayaDirectory.vendorById(n.vendorId)?.category];
        expect(cats, VendorCategory.values, reason: r.name);
        expect(r.lat, inInclusiveRange(-7.36, -7.19), reason: r.name);
        expect(r.lng, inInclusiveRange(112.60, 112.81), reason: r.name);
      }
    });

    test('contoh nilai sesuai tabel "Vendor Terdekat"', () {
      final first = SurabayaDirectory.recipientById('pen-01')!;
      expect(first.name, 'Panti Asuhan Amanah Insan');
      expect(SurabayaDirectory.nearestOf(first, VendorCategory.atk)!.$1.name, 'Makadata Stationery (Manukan)');
      expect(SurabayaDirectory.nearestOf(first, VendorCategory.atk)!.$2, 1.1);
      final last = SurabayaDirectory.recipientById('pen-57')!;
      expect(SurabayaDirectory.nearestOf(last, VendorCategory.konveksi)!.$1.name, 'Sumbu Rayya Busana (Seragam)');
      expect(SurabayaDirectory.nearestOf(last, VendorCategory.konveksi)!.$2, 1.9);
      // Catering Misiani jadi katering terdekat bagi banyak lembaga di Surabaya Utara.
      expect(SurabayaDirectory.servedBy('k3').first.$1.name, 'Rusun Pesapen');
      expect(SurabayaDirectory.servedBy('m5'), isEmpty);
    });

    test('filter lembaga per jenis, wilayah, dan kata kunci', () {
      expect(filterRecipients(kind: 'Rusunawa').length, 15);
      expect(filterRecipients(region: 'Pusat').length, 3);
      expect(filterRecipients(query: 'rungkut').every((r) => '${r.name} ${r.district} ${r.address}'.toLowerCase().contains('rungkut')), isTrue);
      expect(filterRecipients(query: 'tidak ada xyz'), isEmpty);
    });
  });

  test('Lembaga tujuan disimpan & dibaca kembali dari orders.catatan', () {
    final joined = DbMap.joinTarget('Semoga berkah', 'pen-05');
    expect(joined, 'Semoga berkah\nTujuan penyaluran: Yayasan Yatim Piatu Himmatun Ayat Wonorejo');
    expect(DbMap.splitTarget(joined), ('Semoga berkah', 'pen-05'));
    expect(DbMap.joinTarget('', 'pen-05'), 'Tujuan penyaluran: Yayasan Yatim Piatu Himmatun Ayat Wonorejo');
    expect(DbMap.splitTarget('Tujuan penyaluran: Yayasan Yatim Piatu Himmatun Ayat Wonorejo'), ('', 'pen-05'));
    expect(DbMap.joinTarget('Catatan', ''), 'Catatan');
    expect(DbMap.splitTarget('Catatan biasa'), ('Catatan biasa', ''));
  });

  testWidgets('Donatur: pilih lembaga di direktori lalu donasi ke lembaga itu', (tester) async {
    final c = await loginAs(tester, AppRole.donor);
    await tapText(tester, 'Lembaga Penerima Surabaya');
    expect(find.text('Direktori Surabaya'), findsOneWidget);

    await tapText(tester, 'Rusunawa');
    expect(find.text('15 lembaga ditemukan'), findsOneWidget);
    await tapText(tester, 'Rusun Pesapen');
    expect(find.text('Lembaga Penerima'), findsOneWidget);
    expect(find.text('Catering Misiani (Nasi Kotak & Snack Box)'), findsOneWidget);
    expect(find.text('0,4 km'), findsOneWidget);

    await tapText(tester, 'Donasi Makanan ke Lembaga Ini');
    expect(find.text('Buat Donasi Makanan'), findsOneWidget);
    expect(c.read(appStoreProvider).donationDraft.targetRecipientId, 'pen-53');
    expect(find.text('Rusun Pesapen'), findsOneWidget);

    // Total kini = harga paket + ongkir (jarak toko → lembaga) + biaya layanan.
    final lanjutFinder = find.textContaining('Lanjut ke Ringkasan');
    await tester.scrollUntilVisible(lanjutFinder, 300, scrollable: find.byType(Scrollable).first);
    final lanjut = tester.widget<Text>(lanjutFinder).data!;
    final draft = c.read(appStoreProvider).donationDraft;
    expect(draft.targetRecipientId, 'pen-53');
    expect(lanjut, isNot('Lanjut ke Ringkasan (Rp 90.000)')); // sudah termasuk ongkir
    await tapText(tester, lanjut);
    expect(find.text('Lembaga Tujuan'), findsOneWidget);
    await tapText(tester, 'Lanjut Konfirmasi Donasi');
    await tapText(tester, 'Bayar Sekarang (QRIS · Simulasi)');
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);

    final tx = c.read(appStoreProvider).donations.first;
    expect(tx.targetRecipientId, 'pen-53');
    expect(tx.liveTracking!.destinationLabel, 'Rusun Pesapen');
  });

  testWidgets('UMKM & Penerima juga bisa membuka direktori vendor', (tester) async {
    final c = await loginAs(tester, AppRole.umkm);
    await goTo(tester, c, '/directory?tab=vendors', push: true);
    expect(find.text('47 vendor ditemukan'), findsOneWidget);
    await tapText(tester, 'Kurma');
    expect(find.text('5 vendor ditemukan'), findsOneWidget);
    await tapText(tester, 'Toko Kurma Jazirah');
    expect(find.text('Paket Takjil Kurma'), findsOneWidget);
    expect(find.text('Harga: cek ke vendor'), findsOneWidget);
    expect(c.read(routerProvider).state.matchedLocation, '/directory/vendors/m4');
    // Tombol donasi hanya untuk donatur.
    await goTo(tester, c, '/directory/recipients/pen-01', push: true);
    expect(find.text('Donasi Makanan ke Lembaga Ini'), findsNothing);
  });
}
