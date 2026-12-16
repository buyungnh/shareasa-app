import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shareasa_app/core/services/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shareasa_app/core/utils/formatters.dart';
import 'package:shareasa_app/features/umkm/pages/umkm_analytics_page.dart';
import 'package:shareasa_app/shared/models/models.dart';
import 'package:shareasa_app/shared/state/app_store.dart';

import 'helpers.dart';

Future<ProviderContainer> _container() async {
  SharedPreferences.setMockInitialValues({});
  final sp = await SharedPreferences.getInstance();
  final c = ProviderContainer(overrides: [
    sharedPreferencesProvider.overrideWithValue(sp),
    supabaseClientProvider.overrideWithValue(null),
  ]);
  addTearDown(c.dispose);
  return c;
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final f = find.byKey(ValueKey(key));
  await tester.ensureVisible(f);
  await settle(tester);
  await tester.tap(f);
  await settle(tester);
}

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  group('Analitik penjualan UMKM', () {
    test('tanggal tampilan bisa dibaca kembali', () {
      expect(parseDisplayDate('19 Nov 2026, 07:30 WIB'), DateTime(2026, 11, 19, 7, 30));
      final now = DateTime(2026, 12, 16, 9);
      expect(parseDisplayDate('Baru saja', now: now), now);
      expect(parseDisplayDate('-'), isNull);
    });

    test('rekap harian, mingguan, & bulanan dari pesanan Lunas', () {
      final data = AppData.seed();
      final now = DateTime(2026, 11, 20, 10);
      // DON-2026-079: 12 porsi, Lunas, 19 Nov 2026 di umkm-02.
      final daily = buildSalesBuckets(data, 'umkm-02', SalesPeriod.daily, now: now);
      expect(daily, hasLength(14));
      expect(daily[daily.length - 2].portions, 12);
      expect(daily.last.portions, 0);
      expect(daily[daily.length - 2].revenue, data.splitOf(data.donationById('DON-2026-079')!).vendorShare);

      final weekly = buildSalesBuckets(data, 'umkm-02', SalesPeriod.weekly, now: now);
      expect(weekly, hasLength(8));
      expect(weekly.last.portions, 12);

      final monthly = buildSalesBuckets(data, 'umkm-02', SalesPeriod.monthly, now: now);
      expect(monthly, hasLength(6));
      expect(monthly.last.portions, 12);
      expect(monthly.last.orders, 1);

      // Pesanan yang belum Lunas (DON-2026-084, menunggu konfirmasi) tidak dihitung terjual.
      final umkm1 = buildSalesBuckets(data, 'umkm-01', SalesPeriod.monthly, now: now);
      expect(umkm1.fold<int>(0, (s, b) => s + b.portions), 0);
    });

    testWidgets('halaman analitik bisa dibuka dari dasbor & ganti periode', (tester) async {
      final c = await loginAs(tester, AppRole.umkm);
      await tapText(tester, 'Analitik');
      expect(find.text('Analitik Penjualan'), findsOneWidget);
      expect(find.text('Terjual Hari Ini'), findsOneWidget);
      expect(find.text('Rincian per Hari', skipOffstage: false), findsOneWidget);

      await tester.tap(find.text('Mingguan'));
      await settle(tester);
      expect(find.text('Akumulasi per Minggu', skipOffstage: false), findsOneWidget);
      await tester.tap(find.text('Bulanan'));
      await settle(tester);
      expect(find.text('Akumulasi per Bulan', skipOffstage: false), findsOneWidget);
      expect(c.read(appStoreProvider).myUmkmId, 'umkm-01');
    });
  });

  group('Rating dua arah', () {
    testWidgets('Donatur memberi rating UMKM dari Bukti Selesai', (tester) async {
      final c = await loginAs(tester, AppRole.donor);
      await goTo(tester, c, '/donor/donation/DON-2026-079/proof', push: true);
      expect(find.text('Rating & Laporan'), findsOneWidget);

      await _tapKey(tester, 'rate-umkm');
      await settle(tester);
      await _tapKey(tester, 'star-4');
      await tester.tap(find.text('Makanan enak'));
      await tester.enterText(find.byType(TextField).last, 'Mantap, tepat waktu');
      await _tapKey(tester, 'submit-rating');
      await settle(tester);

      final data = c.read(appStoreProvider);
      final r = data.ratingFor('DON-2026-079', AppRole.donor, AppRole.umkm)!;
      expect(r.stars, 4);
      expect(r.tags, ['Makanan enak']);
      expect(r.review, 'Mantap, tepat waktu');
      // Kompatibel dengan rating lama di bukti penyerahan.
      expect(data.donationById('DON-2026-079')!.proof!.rating, 4);
      // UMKM yang dinilai mendapat notifikasi.
      expect(data.notifications.any((n) => n.role == AppRole.umkm && n.category == 'Rating'), isTrue);
      expect(find.text('Ubah Rating'), findsWidgets);
    });

    test('UMKM menilai Donatur & Penerima menilai UMKM (dua arah)', () async {
      final c = await _container();
      final store = c.read(appStoreProvider.notifier);
      store.submitRating(
        txId: 'DON-2026-079',
        from: AppRole.umkm,
        to: const FeedbackParty(role: AppRole.donor, name: 'Nadia Kusuma'),
        stars: 3,
      );
      store.submitRating(
        txId: 'REQ-2026-198',
        from: AppRole.beneficiary,
        to: const FeedbackParty(role: AppRole.umkm, name: 'Warteg Barokah Mas Agung', id: 'umkm-03'),
        stars: 2,
        review: 'Porsi kurang',
      );
      final data = c.read(appStoreProvider);
      // Rating yang sama diperbarui, bukan ditambah dobel.
      expect(data.ratings.where((r) => r.txId == 'DON-2026-079' && r.fromRole == AppRole.umkm), hasLength(1));
      expect(data.ratingFor('DON-2026-079', AppRole.umkm, AppRole.donor)!.stars, 3);
      expect(data.ratingFor('REQ-2026-198', AppRole.beneficiary, AppRole.umkm)!.review, 'Porsi kurang');
      expect(data.ratingsReceived(AppRole.donor).map((r) => r.stars), contains(3));
    });

    test('rating hanya ditawarkan setelah transaksi selesai', () {
      final data = AppData.seed();
      expect(data.feedbackContext('DON-2026-084', AppRole.donor)!.completed, isFalse);
      final done = data.feedbackContext('REQ-2026-198', AppRole.beneficiary)!;
      expect(done.completed, isTrue);
      expect(done.parties.map((p) => p.role), contains(AppRole.umkm));
      expect(done.parties.map((p) => p.role), isNot(contains(AppRole.beneficiary)));
    });
  });

  group('Laporan pengguna', () {
    testWidgets('Penerima melaporkan UMKM, Admin menindak, pelapor dapat kabar', (tester) async {
      final c = await loginAs(tester, AppRole.beneficiary);
      await goTo(tester, c, '/beneficiary/request/REQ-2026-205/status', push: true);

      await _tapKey(tester, 'report-umkm');
      await settle(tester);
      // Kategori wajib dipilih & deskripsi minimal 10 karakter.
      await _tapKey(tester, 'submit-report');
      await settle(tester);
      expect(find.text('Pilih salah satu kategori.'), findsOneWidget);

      await tester.tap(find.text('Pesanan tidak dikirim'));
      await tester.enterText(find.byType(TextField).last, 'Sudah datang ke warung tapi pesanan belum disiapkan.');
      await _tapKey(tester, 'submit-report');
      await settle(tester);

      var data = c.read(appStoreProvider);
      final rep = data.openReportFor('REQ-2026-205', AppRole.beneficiary, AppRole.umkm)!;
      expect(rep.category, 'Pesanan tidak dikirim');
      expect(rep.reportedName, 'Warung Nasi Ibu Sari');
      expect(data.notifications.any((n) => n.role == AppRole.admin && n.title == 'Laporan Pengguna Baru'), isTrue);
      expect(find.textContaining('Dilaporkan'), findsOneWidget);

      c.read(appStoreProvider.notifier).adminUpdateReport(rep.id, ReportStatus.resolved, note: 'UMKM sudah ditegur.');
      data = c.read(appStoreProvider);
      expect(data.reports.firstWhere((r) => r.id == rep.id).status, ReportStatus.resolved);
      expect(
        data.notifications.any((n) => n.role == AppRole.beneficiary && n.title == 'Laporan ${rep.id}: Selesai Ditindak'),
        isTrue,
      );
    });

    testWidgets('Admin melihat & menindak laporan di panel Laporan Pengguna', (tester) async {
      final c = await loginAs(tester, AppRole.admin);
      await goTo(tester, c, '/admin/reports', push: true);
      expect(find.text('LAP-2026-104512'), findsOneWidget);
      await tester.tap(find.text('Selesai Ditindak'));
      await settle(tester);
      await tester.tap(find.text('Simpan'));
      await settle(tester);
      expect(c.read(appStoreProvider).reports.first.status, ReportStatus.resolved);
      expect(find.text('Tidak Ada Laporan'), findsOneWidget);
    });

    testWidgets('halaman Rating & Laporan Saya', (tester) async {
      final c = await loginAs(tester, AppRole.beneficiary);
      await goTo(tester, c, '/feedback', push: true);
      expect(find.text('Rating Anda sebagai Penerima'), findsOneWidget);
      expect(find.textContaining('Warteg Barokah Mas Agung'), findsWidgets);
      await tester.ensureVisible(find.textContaining('Laporan Saya ('));
      await settle(tester);
      await tester.tap(find.textContaining('Laporan Saya ('));
      await settle(tester);
      expect(find.text('LAP-2026-104512'), findsOneWidget);
    });
  });

  group('FAQ per peran', () {
    testWidgets('UMKM melihat FAQ UMKM, bisa ganti ke FAQ Penerima', (tester) async {
      final c = await loginAs(tester, AppRole.umkm);
      await goTo(tester, c, '/help?role=umkm', push: true);
      expect(find.text('Kapan uang pesanan masuk ke dompet saya?', skipOffstage: false), findsOneWidget);
      expect(find.text('Apakah saya harus membayar makanan?', skipOffstage: false), findsNothing);

      await tester.ensureVisible(find.text('FAQ Penerima'));
      await settle(tester);
      await tester.tap(find.text('FAQ Penerima'));
      await settle(tester);
      expect(find.text('Apakah saya harus membayar makanan?', skipOffstage: false), findsOneWidget);
      expect(find.text('Kapan uang pesanan masuk ke dompet saya?', skipOffstage: false), findsNothing);

      await tester.ensureVisible(find.text('FAQ Donatur'));
      await settle(tester);
      await tester.tap(find.text('FAQ Donatur'));
      await settle(tester);
      expect(find.text('Ke mana uang donasi saya masuk?', skipOffstage: false), findsOneWidget);
    });
  });

  group('Escrow & notifikasi order di dasbor UMKM', () {
    test('dana Lunas ditahan sampai pesanan selesai, lalu baru bisa cair', () async {
      final c = await _container();
      final store = c.read(appStoreProvider.notifier);
      // DON-2026-084 (umkm-01) dikonfirmasi Lunas tapi belum disalurkan.
      store.adminConfirmPayment('DON-2026-084', approved: true);
      var data = c.read(appStoreProvider);
      expect(data.escrowHeldOrders(umkmId: 'umkm-01').map((d) => d.id), contains('DON-2026-084'));
      expect(data.payoutEligible(umkmId: 'umkm-01').map((d) => d.id), isNot(contains('DON-2026-084')));
      expect(data.escrowHeldAmount(umkmId: 'umkm-01'), greaterThan(0));

      store.setDonationStatus('DON-2026-084', DonationStatus.completed);
      data = c.read(appStoreProvider);
      expect(data.escrowHeldOrders(umkmId: 'umkm-01'), isEmpty);
      expect(data.payoutEligible(umkmId: 'umkm-01').map((d) => d.id), contains('DON-2026-084'));
    });

    testWidgets('order baru masuk ke kotak Pesanan Masuk di dasbor UMKM', (tester) async {
      final c = await loginAs(tester, AppRole.umkm);
      expect(find.byKey(const ValueKey('umkm-order-inbox')), findsOneWidget);
      final before = c.read(appStoreProvider).notifications.where((n) => n.role == AppRole.umkm && !n.read).length;

      c.read(appStoreProvider.notifier).submitFoodRequest();
      await tester.pump(const Duration(seconds: 6));
      await settle(tester);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('umkm-order-inbox')),
          matching: find.text('Permintaan Makanan Baru Masuk'),
        ),
        findsOneWidget,
      );
      expect(c.read(appStoreProvider).notifications.where((n) => n.role == AppRole.umkm && !n.read).length, before + 1);
    });
  });
}
