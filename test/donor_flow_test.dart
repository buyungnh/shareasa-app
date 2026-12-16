import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shareasa_app/core/routing/app_router.dart';
import 'package:shareasa_app/shared/models/models.dart';
import 'package:shareasa_app/shared/state/app_store.dart';

import 'helpers.dart';


void main() {
  testWidgets('Donatur: donasi sponsor UMKM sampai halaman status', (tester) async {
    final c = await loginAs(tester, AppRole.donor);
    expect(find.text('JEMBATANI KEBAIKAN & BERBAGI PANGAN'), findsOneWidget);
    final before = c.read(appStoreProvider).donations.length;
    final pointsBefore = c.read(appStoreProvider).profileOf(AppRole.donor).points;
    // Titik antar = lokasi toko umkm-01 (jarak 0 km) → GoSend: tarif dasar Rp15.000 + layanan Rp2.000.
    c.read(appStoreProvider.notifier).setUserLocation(-7.3203, 112.7757);

    await tapText(tester, 'Donasi Makanan');
    expect(find.text('Buat Donasi Makanan'), findsOneWidget);
    await tapText(tester, 'QRIS');
    expect(find.text('QRIS'), findsOneWidget);
    for (final removed in const [
      'BCA Virtual Account',
      'Mandiri Virtual Account',
      'GoPay',
      'OVO',
      'DANA',
      'COD (Bayar di Tempat)',
    ]) {
      expect(find.text(removed), findsNothing);
    }
    await tapText(tester, 'Lanjut ke Ringkasan (Rp 116.220)');
    expect(find.text('Ringkasan Donasi'), findsOneWidget);
    await tapText(tester, 'Lanjut Konfirmasi Donasi');
    await tapText(tester, 'Konfirmasi Pembayaran QRIS');
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);

    final data = c.read(appStoreProvider);
    expect(data.donations.length, before + 1);
    expect(data.donations.first.isSimulated, isFalse);
    expect(data.donations.first.paymentConfirmationStatus, PaymentConfirmationStatus.awaitingUpload);
    // 90.000 paket + 9.000 pajak restoran 10% + 15.000 ongkir + 2.000 biaya admin + 220 PPN 11% biaya admin
    expect(data.donations.first.totalAmount, 116220);
    expect((data.donations.first.shippingFee, data.donations.first.serviceFee), (15000, 2000));
    expect((data.donations.first.foodTax, data.donations.first.adminTax), (9000, 220));
    expect(data.profileOf(AppRole.donor).points, pointsBefore + 50);
    expect(find.text('Status Donasi'), findsOneWidget);
    expect(c.read(routerProvider).state.matchedLocation, startsWith('/donor/donation/'));
  });

  testWidgets('Donatur: kalkulator fidyah menghitung hari × orang × tarif', (tester) async {
    final c = await loginAs(tester, AppRole.donor);
    c.read(routerProvider).go('/donor/fidyah');
    await settle(tester);
    await tapText(tester, 'Mulai Hitung & Bayar Fidyah');
    // Bawaan: 5 hari × 1 orang × Rp60.000
    expect(find.text('Rp 300.000'), findsWidgets);

    await tester.tap(find.byIcon(Icons.add_rounded).first);
    await settle(tester);
    expect(c.read(appStoreProvider).fidyahDraft.days, 6);
    expect(find.text('Rp 360.000'), findsWidgets);

    await tapText(tester, 'Lanjut Pembayaran');
    await tapText(tester, 'QRIS');
    expect(find.text('QRIS'), findsOneWidget);
    for (final removed in const [
      'BCA Virtual Account',
      'Mandiri Virtual Account',
      'GoPay',
      'OVO',
      'DANA',
      'COD (Bayar di Tempat)',
    ]) {
      expect(find.text(removed), findsNothing);
    }
    // Wajib memilih panti/lembaga dulu; tanpa itu tidak bisa lanjut.
    expect(find.text('Berbagi ke Panti / Lembaga Mana?'), findsOneWidget);
    await tapText(tester, 'Tinjau Ringkasan Fidyah');
    expect(find.text('Formulir Pembayaran Fidyah'), findsOneWidget);

    // Setelah lembaga dipilih, warung makan penyalur diacak otomatis.
    final store = c.read(appStoreProvider.notifier);
    store.chooseFidyahRecipient('pen-53');
    await settle(tester);
    final draft = c.read(appStoreProvider).fidyahDraft;
    expect(draft.targetRecipientId, 'pen-53');
    expect(store.fidyahUmkmCandidates().map((u) => u.id), contains(draft.umkmId));
    expect(find.text('Warung Makan Penyalur (dipilih acak)'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5)); // tunggu toast peringatan hilang

    await tapText(tester, 'Tinjau Ringkasan Fidyah');
    await tapText(tester, 'Konfirmasi & Tunaikan Fidyah');
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);

    final tx = c.read(appStoreProvider).donations.first;
    expect(tx.isFidyah, isTrue);
    expect(tx.targetRecipientId, 'pen-53');
    expect(tx.umkmId, draft.umkmId);
    expect(tx.totalAmount, 360000);
    expect(tx.portions, 18);
    expect(find.text('Belum Unggah Bukti'), findsWidgets);
  });

  testWidgets('Donatur: riwayat, detail, pelacakan & update lokasi simulasi', (tester) async {
    final c = await loginAs(tester, AppRole.donor);
    c.read(routerProvider).go('/donor/history');
    await settle(tester);
    expect(find.text('Semua (3)'), findsOneWidget);
    await tapText(tester, 'Fidyah');
    expect(find.text('Penyaluran Fidyah (5 Hari)'), findsOneWidget);

    c.read(routerProvider).push('/donor/donation/DON-2026-084/track');
    await settle(tester);
    expect(find.text('Live Tracking Donasi'), findsOneWidget);
    await tapText(tester, 'Update Lokasi');
    expect(c.read(appStoreProvider).donationById('DON-2026-084')!.status, DonationStatus.ready);
  });

  testWidgets('Donatur: bukti pengiriman bisa dibuka dari peta pelacakan donasi selesai', (tester) async {
    final c = await loginAs(tester, AppRole.donor);
    c.read(routerProvider).push('/donor/donation/DON-2026-079/track');
    await settle(tester);
    expect(find.text('Donasi tiba pada 19 Nov 2026'), findsOneWidget);
    expect(find.text('Bukti Foto'), findsOneWidget);

    await tapText(tester, 'Lihat Bukti Pengiriman');
    expect(find.text('Bukti Pengiriman'), findsWidgets);
    expect(find.text('1/2'), findsOneWidget);
    expect(find.text('JAWA TIMUR KOTA SURABAYA'), findsWidgets);
    expect(find.textContaining("7°15'59"), findsWidgets);

    await tester.tap(find.byIcon(Icons.qr_code_2_rounded));
    await settle(tester);
    expect(find.text('2/2'), findsOneWidget);
    expect(find.text('DITERIMA'), findsOneWidget);

    await tapText(tester, 'Lihat E-Struk & Beri Ulasan');
    expect(find.text('Bukti Selesai Donasi'), findsOneWidget);
  });

  testWidgets('Peran lain tidak bisa membuka rute donatur', (tester) async {
    final c = await loginAs(tester, AppRole.beneficiary);
    c.read(routerProvider).go('/donor/home');
    await settle(tester);
    expect(c.read(routerProvider).state.matchedLocation, '/beneficiary/home');
  });

  testWidgets('Donatur: form donasi hanya paket UMKM, tanpa donasi makanan sendiri', (tester) async {
    final c = await loginAs(tester, AppRole.donor);
    // Draf lama bermode donasi langsung tetap dialihkan ke paket UMKM.
    c.read(appStoreProvider.notifier).updateDonationDraft((d) => d.copyWith(mode: DonationMode.directFood));
    c.read(appStoreProvider.notifier).setUserLocation(-7.3203, 112.7757);
    await goTo(tester, c, '/donor/donate/new', push: true);
    expect(find.text('Donasi Makanan Sendiri'), findsNothing);
    expect(find.text('Nama / Jenis Makanan'), findsNothing);
    expect(find.text('Pilih Paket Makanan UMKM'), findsOneWidget);
    final next = find.textContaining('Lanjut ke Ringkasan');
    await tester.scrollUntilVisible(next, 300, scrollable: find.byType(Scrollable).first);
    await settle(tester);
    await tester.tap(next);
    await settle(tester);
    expect(c.read(appStoreProvider).donationDraft.mode, DonationMode.umkmSponsor);
    expect(c.read(routerProvider).state.matchedLocation, '/donor/donate/summary');
  });
}
