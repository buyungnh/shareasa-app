import 'package:flutter_test/flutter_test.dart';
import 'package:shareasa_app/shared/models/models.dart';
import 'package:shareasa_app/shared/state/app_store.dart';

import 'helpers.dart';

Donation _order({
  required int total,
  int shipping = 0,
  int service = 0,
  int discount = 0,
  String courier = 'GoSend',
  DonationType type = DonationType.food,
  DonationStatus status = DonationStatus.completed,
  String payment = 'lunas',
  String payoutId = '',
}) =>
    Donation(
      id: 'DON-T',
      type: type,
      foodName: 'Paket Uji',
      umkmId: 'umkm-01',
      umkmName: 'Warung Uji',
      donorName: 'Donatur',
      portions: 1,
      totalAmount: total,
      paymentMethod: 'QRIS',
      status: status,
      createdAt: 'Baru saja',
      scheduledDate: '-',
      courier: courier,
      shippingFee: shipping,
      serviceFee: service,
      discountAmount: discount,
      paymentStatusDb: payment,
      payoutId: payoutId,
    );

void main() {
  const s = PayoutSettings(); // komisi 10%, 23:59, wajib selesai, GoSend di Admin, Vendor ke vendor

  group('Bagi hasil vendor & Shareasa', () {
    test('GoSend: ongkir tetap di Admin, vendor dapat makanan - 10%', () {
      // makanan 83.000 + ongkir 15.000 + layanan 2.000 = 100.000
      final x = Payout.split(_order(total: 100000, shipping: 15000, service: 2000), s);
      expect(x.foodSubtotal, 83000);
      expect(x.commission, 8300);
      expect(x.vendorShare, 74700);
      expect(x.platformShare, 25300); // 8.300 komisi + 2.000 layanan + 15.000 ongkir GoSend
      expect(x.shippingKeptByAdmin, 15000);
    });

    test('Diantar Vendor: ongkir 100% ke vendor', () {
      final x = Payout.split(_order(total: 101000, shipping: 10000, service: 1000, courier: 'Diantar Vendor'), s);
      expect(x.foodSubtotal, 90000);
      expect(x.vendorShare, 90000 - 9000 + 10000);
      expect(x.platformShare, 9000 + 1000);
    });

    test('Diskon voucher ditanggung Shareasa, vendor tetap utuh', () {
      final x = Payout.split(
        _order(total: 95000, shipping: 10000, service: 1000, discount: 5000, courier: 'Diantar Vendor'),
        s,
      );
      expect(x.foodSubtotal, 89000);
      expect(x.vendorShare, 89000 - 8900 + 10000);
      expect(x.vendorShare + x.platformShare, 95000);
    });

    test('Fidyah memakai komisi fidyah tersendiri', () {
      final x = Payout.split(
        _order(total: 300000, type: DonationType.fidyah),
        s.copyWith(fidyahCommissionPercent: 5),
      );
      expect(x.commission, 15000);
      expect(x.vendorShare, 285000);
    });

    test('Pengaturan fleksibel: komisi 0% & ongkir GoSend ke vendor', () {
      final x = Payout.split(
        _order(total: 100000, shipping: 15000, service: 2000),
        s.copyWith(commissionPercent: 0, gosendShippingToVendor: true),
      );
      expect(x.vendorShare, 98000);
      expect(x.platformShare, 2000);
    });

    test('Syarat cair: Lunas + selesai; bisa diubah jadi cukup Lunas', () {
      final belumSelesai = _order(total: 50000, status: DonationStatus.preparing);
      expect(Payout.isEligible(belumSelesai, s), isFalse);
      expect(Payout.isEligible(belumSelesai, s.copyWith(requireCompleted: false)), isTrue);
      expect(Payout.isEligible(_order(total: 50000, payment: 'menunggu_konfirmasi'), s), isFalse);
      expect(Payout.isEligible(_order(total: 50000, status: DonationStatus.cancelled), s), isFalse);
      expect(Payout.isEligible(_order(total: 50000, payoutId: 'PAY-1'), s), isFalse);
      expect(Payout.isEligible(_order(total: 50000), s), isTrue);
    });

    test('Jadwal berikutnya: hari ini 23:59, atau besok bila sudah lewat', () {
      expect(s.nextRunAfter(DateTime(2026, 12, 16, 10)), DateTime(2026, 12, 16, 23, 59));
      expect(s.nextRunAfter(DateTime(2026, 12, 16, 23, 59, 30)), DateTime(2026, 12, 17, 23, 59));
    });
  });

  testWidgets('Pencairan 23:59: saldo masuk dompet vendor, tidak dobel, lalu Admin tandai transfer', (tester) async {
    final c = await loginAs(tester, AppRole.admin);
    final store = c.read(appStoreProvider.notifier);
    final eligible = c.read(appStoreProvider).payoutEligible();
    expect(eligible, isNotEmpty);
    final expectedPerVendor = <String, int>{};
    for (final d in eligible) {
      expectedPerVendor.update(d.umkmId, (v) => v + c.read(appStoreProvider).splitOf(d).vendorShare,
          ifAbsent: () => c.read(appStoreProvider).splitOf(d).vendorShare);
    }

    // Sebelum jam cair: belum ada pencairan.
    expect(store.autoPayoutTick(DateTime(2026, 12, 16, 23, 58)), isEmpty);
    // Tepat 23:59: pencairan otomatis berjalan, satu batch per vendor.
    final batches = store.autoPayoutTick(DateTime(2026, 12, 16, 23, 59));
    expect(batches.length, expectedPerVendor.length);
    for (final b in batches) {
      expect(b.amount, expectedPerVendor[b.umkmId]);
      expect(c.read(appStoreProvider).walletBalance(b.umkmId), b.amount);
    }
    // Tidak dicairkan dua kali.
    expect(store.autoPayoutTick(DateTime(2026, 12, 16, 23, 59, 40)), isEmpty);
    expect(store.runDailyPayout(), isEmpty);
    expect(c.read(appStoreProvider).payoutEligible(), isEmpty);

    // Admin mentransfer manual lalu menandai.
    final b = batches.first;
    store.adminMarkPayoutTransferred(b.id, note: 'Ref BCA 7781');
    final data = c.read(appStoreProvider);
    expect(data.walletBalance(b.umkmId), 0);
    expect(data.walletTransferred(b.umkmId), b.amount);

    await goTo(tester, c, '/admin/payouts');
    expect(find.text('Pencairan Vendor'), findsOneWidget);
    expect(find.text('Pengaturan Pencairan'), findsOneWidget);
  });

  testWidgets('Minimum cair: saldo kecil dibawa ke hari berikutnya', (tester) async {
    final c = await loginAs(tester, AppRole.admin);
    final store = c.read(appStoreProvider.notifier);
    store.adminUpdatePayoutSettings(c.read(appStoreProvider).payoutSettings.copyWith(minPayout: 100000000));
    expect(store.runDailyPayout(), isEmpty);
    expect(c.read(appStoreProvider).payoutEligible(), isNotEmpty);
  });

  testWidgets('UMKM: Dompet Saya menampilkan saldo, rekening & riwayat', (tester) async {
    final c = await loginAs(tester, AppRole.umkm);
    final store = c.read(appStoreProvider.notifier);
    final myId = c.read(appStoreProvider).myUmkmId;

    await goTo(tester, c, '/umkm/wallet', push: true);
    expect(find.text('Dompet Saya'), findsOneWidget);
    expect(find.text('Aturan Pencairan'), findsOneWidget);

    store.setBankAccount(
      myId,
      const VendorBankAccount(bankName: 'BCA', accountNumber: '1234567890', accountHolder: 'Warung Uji'),
    );
    await settle(tester);
    expect(find.text('BCA · 1234567890 · a.n. Warung Uji'), findsOneWidget);
  });
}
