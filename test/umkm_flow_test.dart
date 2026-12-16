import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shareasa_app/shared/models/models.dart';
import 'package:shareasa_app/shared/state/app_store.dart';

import 'helpers.dart';

void main() {
  testWidgets('UMKM: dasbor menampilkan KPI, shortcut dompet & analitik, dan permintaan masuk', (tester) async {
    await loginAs(tester, AppRole.umkm);
    expect(find.text('Warung Nasi Ibu Sari'), findsOneWidget);
    expect(find.text('Saldo Rekening Shareasa'), findsOneWidget);
    expect(find.text('Dasbor Analitik Toko'), findsOneWidget);
    expect(find.text('Perlu Konfirmasi (1)'), findsOneWidget);
    expect(find.text('1 Baru'), findsOneWidget);
  });

  testWidgets('UMKM: halaman Dasbor Analitik UMKM menampilkan metrik pembelian & ekspor CSV', (tester) async {
    final c = await loginAs(tester, AppRole.umkm);
    await goTo(tester, c, '/umkm/analytics', push: true);
    expect(find.text('Analitik Penjualan'), findsOneWidget);
    expect(find.text('Total Omzet'), findsOneWidget);
    expect(find.text('Total Pembelian'), findsOneWidget);
    expect(find.text('Porsi Terjual'), findsOneWidget);
    expect(find.text('Saldo Dompet'), findsOneWidget);
    expect(find.text('Tren Pembelian 7 Hari Terakhir'), findsOneWidget);
    expect(find.text('Produk Terlaris'), findsOneWidget);

    await tapText(tester, 'Ekspor CSV');
    expect(find.text('Laporan Analitik Toko (CSV)'), findsOneWidget);
    await tapText(tester, 'Tutup');
  });

  testWidgets('UMKM: tambah produk baru dengan validasi harga minimal', (tester) async {
    final c = await loginAs(tester, AppRole.umkm);
    await goTo(tester, c, '/umkm/products');
    await tapText(tester, 'Tambah');
    expect(find.text('Tambah Produk Baru'), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Paket Nasi Rendang');
    await tester.enterText(fields.at(1), '4000');
    // Deskripsi = kolom teks terakhir (di bawah, perlu digulir).
    final list = find.byType(ListView).first;
    await tester.dragUntilVisible(find.textContaining('Deskripsi Komposisi'), list, const Offset(0, -200));
    await settle(tester);
    await tester.enterText(find.byType(TextFormField).last, 'Nasi, rendang sapi, sayur daun singkong.');
    await tapText(tester, 'Simpan Produk Baru');

    // Kembali ke atas form: kolom nama & harga dimuat lagi (urutan indeks normal).
    tester.state<ScrollableState>(find.descendant(of: list, matching: find.byType(Scrollable)).first).position.jumpTo(0);
    await settle(tester);
    expect(find.text('Harga minimal Rp 5.000.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(1), '22000');
    await tapText(tester, 'Simpan Produk Baru');
    final added = c.read(appStoreProvider).products.first;
    expect(added.name, 'Paket Nasi Rendang');
    expect(added.pricePerPortion, 22000);
    expect(added.umkmId, 'umkm-01');
  });

  testWidgets('UMKM: setujui permintaan → penerima dapat notifikasi', (tester) async {
    final c = await loginAs(tester, AppRole.umkm);
    await goTo(tester, c, '/umkm/requests/REQ-2026-206', push: true);
    await tapText(tester, 'Setujui Permintaan');
    final data = c.read(appStoreProvider);
    expect(data.requestById('REQ-2026-206')!.status, RequestStatus.approved);
    expect(data.notifications.first.role, AppRole.beneficiary);
    expect(find.text('Kelola Status Distribusi'), findsOneWidget);
  });

  testWidgets('UMKM: tolak permintaan dengan alasan & stok dikembalikan', (tester) async {
    final c = await loginAs(tester, AppRole.umkm);
    final stockBefore = c.read(appStoreProvider).foodById('food-05')!.stockAvailable;
    await goTo(tester, c, '/umkm/requests/REQ-2026-206', push: true);
    await tapText(tester, 'Tolak');
    await tester.enterText(find.byType(TextFormField).last, 'Bubur sudah habis hari ini.');
    await tester.tap(find.text('Tolak Permintaan').last);
    await settle(tester);
    final r = c.read(appStoreProvider).requestById('REQ-2026-206')!;
    expect(r.status, RequestStatus.rejected);
    expect(r.rejectionReason, 'Bubur sudah habis hari ini.');
    expect(c.read(appStoreProvider).foodById('food-05')!.stockAvailable, stockBefore + 2);
  });

  testWidgets('UMKM: unggah bukti menyelesaikan donasi & memberi tahu donatur', (tester) async {
    final c = await loginAs(tester, AppRole.umkm);
    await goTo(tester, c, '/umkm/distributions/DON-2026-084/status', push: true);
    await tapText(tester, 'Unggah Bukti & Tandai Selesai');
    expect(find.text('Ambil Foto Bukti Pengiriman'), findsOneWidget);
    expect(find.text('Kamera'), findsOneWidget);
    expect(find.text('Galeri'), findsOneWidget);

    // Tombol Kamera membuka kamera in-app; di lingkungan test tidak ada kamera → pesan fallback.
    await tapText(tester, 'Kamera');
    expect(find.text('Foto Bukti Pengiriman'), findsWidgets);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump();
    expect(find.text('Kamera Tidak Tersedia'), findsOneWidget);
    expect(find.text('Buka Kamera Bawaan'), findsOneWidget);
    await tester.tap(find.byTooltip('Tutup kamera'));
    await settle(tester);
    expect(find.text('Ambil Foto Bukti Pengiriman'), findsOneWidget);

    // Tanpa foto tidak bisa diselesaikan.
    await tapText(tester, 'Simpan & Selesaikan');
    expect(find.text('Foto bukti pengiriman wajib diunggah (kamera atau galeri).'), findsOneWidget);
    expect(c.read(appStoreProvider).donationById('DON-2026-084')!.status, isNot(DonationStatus.completed));

    await tapText(tester, 'Tidak ada kamera? Pakai foto contoh');
    expect(find.text('Foto Contoh'), findsOneWidget);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Bpk. Darto');
    await tester.enterText(fields.at(1), 'Posko Buahbatu');
    await tapText(tester, 'Simpan & Selesaikan');

    final data = c.read(appStoreProvider);
    final d = data.donationById('DON-2026-084')!;
    expect(d.status, DonationStatus.completed);
    expect(d.proof!.receivedBy, 'Bpk. Darto');
    expect(data.notifications.first.title, 'Bukti Penyerahan Donasi Diunggah!');
    expect(data.chatByTx('DON-2026-084')!.unreadForDonor, 2);
  });

  testWidgets('UMKM: form tambah & edit produk menampilkan opsi unggah foto dan aman untuk URL foto', (tester) async {
    final c = await loginAs(tester, AppRole.umkm);
    await goTo(tester, c, '/umkm/products/add');
    expect(find.text('Foto Produk'), findsOneWidget);
    expect(find.text('Pilih dari Galeri'), findsOneWidget);
    expect(find.text('Kamera'), findsOneWidget);

    final store = c.read(appStoreProvider.notifier);
    final created = store.addProduct(
      const FoodProduct(
        id: '',
        umkmId: '',
        name: 'Ayam Bakar Foto URL',
        pricePerPortion: 18000,
        stockAvailable: 12,
        cookingTime: '09.00 WIB',
        expiryTime: '17.00 WIB',
        pickupWindow: '11.00 - 16.00 WIB',
        image: 'https://example.com/produk-ayam.jpg',
        description: 'Ayam bakar bumbu kecap manis dan sambal.',
      ),
    );
    await settle(tester);

    await goTo(tester, c, '/umkm/products/${created.id}/edit');
    expect(tester.takeException(), isNull);
    expect(find.text('Ganti dari Galeri'), findsOneWidget);
    expect(find.text('Hapus Foto'), findsOneWidget);
  });
}
