import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shareasa_app/features/auth/state/auth_controller.dart';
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

  group('Pajak & rincian pembayaran', () {
    test('Tagihan: makanan + pajak resto 10% + ongkir + biaya admin + PPN 11% − diskon', () {
      final c = OrderCharges.compute(food: 83000, shipping: 15000, adminFee: 2000, settings: s);
      expect(c.foodTax, 8300);
      expect(c.adminTax, 220);
      expect(c.total, 83000 + 8300 + 15000 + 2000 + 220);
      // Fidyah tidak dikenai pajak.
      final f = OrderCharges.compute(food: 300000, settings: s, fidyah: true);
      expect((f.foodTax, f.adminTax, f.total), (0, 0, 300000));
      // Tarif 0% = tidak dipungut.
      final none = OrderCharges.compute(
        food: 83000,
        adminFee: 2000,
        settings: s.copyWith(restaurantTaxPercent: 0, adminVatPercent: 0),
      );
      expect(none.totalTax, 0);
    });

    test('Bagi hasil dengan pajak selalu pas: vendor + untung Shareasa + PPN = dibayar donatur', () {
      final c = OrderCharges.compute(food: 83000, shipping: 15000, adminFee: 2000, discount: 5000, settings: s);
      final d = _order(total: c.total, shipping: 15000, service: 2000, discount: 5000)
          .copyWith(foodTax: c.foodTax, adminTax: c.adminTax);
      final x = Payout.split(d, s);
      expect(x.foodSubtotal, 83000); // harga makanan tetap utuh walau ada pajak & diskon
      expect(x.commission, 8300);
      expect(x.vendorShare, 83000 - 8300 + 8300); // + pajak resto yang wajib disetor vendor
      expect(x.vendorNetIncome, 83000 - 8300);
      expect(x.platformShare, 8300 + 2000 + 15000 - 5000);
      expect(x.adminTax, 220);
      expect(x.vendorShare + x.platformShare + x.adminTax, d.totalAmount);
    });

    test('Diskon keranjang dibagi berurutan tanpa total pesanan negatif', () {
      final orders = [
        OrderCharges.compute(food: 3000, settings: s),
        OrderCharges.compute(food: 50000, shipping: 15000, adminFee: 2000, settings: s),
      ];
      final out = OrderCharges.allocateDiscount(orders, 10000);
      expect(out[0].discount, orders[0].gross);
      expect(out.fold<int>(0, (t, o) => t + o.discount), 10000);
      expect(out.every((o) => o.total >= 0), isTrue);
    });
  });

  testWidgets('Checkout keranjang: diskon & total yang ditagih sama persis dengan rincian keranjang', (tester) async {
    final c = await loginAs(tester, AppRole.donor);
    final store = c.read(appStoreProvider.notifier);
    store.setUserLocation(-7.2905, 112.7398);
    store.addToCart('food-01', portions: 2);
    store.addToCart('food-02', portions: 1);
    final data = c.read(appStoreProvider);
    final groups = data.shipmentsFor(data.cart, courierId: 'gosend', targetRecipientId: '');
    final voucher = data.voucherByCode('BERBAGI10')!;
    final subtotal = groups.fold<int>(0, (t, g) => t + g.subtotal);
    final shipping = groups.fold<int>(0, (t, g) => t + g.shippingFee);
    final discount = voucher.calculateDiscount(subtotal, shipping);
    final shown = OrderCharges.sum(data.cartCharges(groups, discount: discount));

    final created = store.checkoutCart(
      deliveryAddress: 'Jl. Uji',
      courierId: 'gosend',
      scheduledDate: 'Hari ini',
      voucherCode: 'BERBAGI10',
    );
    final charged = OrderCharges.sum(created.map(OrderCharges.of));
    expect(charged.discount, discount); // dulu: diskon dihitung ulang dari item pertama saja
    expect(created.fold<int>(0, (t, d) => t + d.totalAmount), shown.total);
    expect((charged.foodTax, charged.adminTax), (shown.foodTax, shown.adminTax));
    for (final d in created) {
      final x = c.read(appStoreProvider).splitOf(d);
      expect(x.vendorShare + x.platformShare + x.adminTax, d.totalAmount, reason: d.id);
    }
  });

  testWidgets('Saldo UMKM otomatis terisi saat Lunas (Dual ACC) & UMKM konfirmasi pencairan dana', (tester) async {
    final c = await loginAs(tester, AppRole.umkm);
    final store = c.read(appStoreProvider.notifier);
    final myId = c.read(appStoreProvider).myUmkmId;

    // DON-2026-084 awalnya menunggu ACC Admin & UMKM -> saldo umkm-01 masih 0.
    expect(c.read(appStoreProvider).walletBalance(myId), 0);

    // Dual ACC (UMKM + Admin) -> otomatis Lunas & saldo masuk ke Saldo Rekening Shareasa UMKM.
    expect(store.umkmConfirmPayment('DON-2026-084', approved: true), isTrue);
    expect(c.read(appStoreProvider).walletBalance(myId), 0);
    store.adminConfirmPayment('DON-2026-084', approved: true);

    final don = c.read(appStoreProvider).donationById('DON-2026-084')!;
    final expectedShare = c.read(appStoreProvider).splitOf(don).vendorShare;
    expect(don.isFullyPaymentConfirmed, isTrue);
    expect(c.read(appStoreProvider).walletBalance(myId), expectedShare);

    // Pencairan gagal bila rekening kosong atau nominal melebihi saldo.
    store.setBankAccount(myId, const VendorBankAccount());
    expect((await store.umkmWithdrawFunds(myId)).ok, isFalse);

    store.setBankAccount(
      myId,
      const VendorBankAccount(bankName: 'BCA', accountNumber: '1234567890', accountHolder: 'Warung Ibu Sari'),
    );
    expect((await store.umkmWithdrawFunds(myId, amount: expectedShare + 1000)).ok, isFalse);

    // Pengajuan pencairan sebagian -> menunggu transfer Admin, saldo ditahan, total_ditransfer belum bertambah.
    final partial = await store.umkmWithdrawFunds(myId, amount: 50000, note: 'Tarik sebagian');
    expect(partial.ok, isTrue);
    expect(c.read(appStoreProvider).walletBalance(myId), expectedShare - 50000);
    expect(c.read(appStoreProvider).walletTransferred(myId), 0);
    expect(partial.batch!.isTransferred, isFalse);
    expect(partial.batch!.status, PayoutBatchStatus.pendingTransfer);
    expect(partial.batch!.balanceAlreadyDeducted, isTrue);
    expect(partial.batch!.bankName, 'BCA');

    // Admin menandai transfer -> saldo TIDAK terpotong ganda, total ditransfer bertambah.
    store.adminMarkPayoutTransferred(partial.batch!.id, note: 'Ref BCA 7781');
    expect(c.read(appStoreProvider).walletBalance(myId), expectedShare - 50000);
    expect(c.read(appStoreProvider).walletTransferred(myId), 50000);
    final updatedPartial = c.read(appStoreProvider).payoutBatches.firstWhere((b) => b.id == partial.batch!.id);
    expect(updatedPartial.status, PayoutBatchStatus.transferred);
    expect(updatedPartial.note, 'Ref BCA 7781');

    // Pengajuan sisa saldo lalu ditransfer Admin.
    final rest = await store.umkmWithdrawFunds(myId);
    expect(rest.ok, isTrue);
    expect(c.read(appStoreProvider).walletBalance(myId), 0);
    expect(c.read(appStoreProvider).walletTransferred(myId), 50000);
    expect(rest.batch!.isTransferred, isFalse);

    store.adminMarkPayoutTransferred(rest.batch!.id);
    expect(c.read(appStoreProvider).walletBalance(myId), 0);
    expect(c.read(appStoreProvider).walletTransferred(myId), expectedShare);
  });

  testWidgets('Minimum cair: nominal di bawah minimum ditolak saat pencairan', (tester) async {
    final c = await loginAs(tester, AppRole.umkm);
    final store = c.read(appStoreProvider.notifier);
    final myId = c.read(appStoreProvider).myUmkmId;
    store.umkmConfirmPayment('DON-2026-084', approved: true);
    store.adminConfirmPayment('DON-2026-084', approved: true);
    store.adminUpdatePayoutSettings(c.read(appStoreProvider).payoutSettings.copyWith(minPayout: 100000000));
    final res = await store.umkmWithdrawFunds(myId);
    expect(res.ok, isFalse);
    expect(c.read(appStoreProvider).walletBalance(myId), greaterThan(0));
  });

  testWidgets('UMKM: Dompet & Pencairan Dana menampilkan saldo, tombol cairkan, rekening & riwayat', (tester) async {
    final c = await loginAs(tester, AppRole.umkm);
    final store = c.read(appStoreProvider.notifier);
    final myId = c.read(appStoreProvider).myUmkmId;
    store.umkmConfirmPayment('DON-2026-084', approved: true);
    store.adminConfirmPayment('DON-2026-084', approved: true);

    await goTo(tester, c, '/umkm/wallet', push: true);
    expect(find.text('Dompet & Pencairan Dana'), findsOneWidget);
    expect(find.text('Saldo Rekening Shareasa'), findsOneWidget);
    expect(find.textContaining('Cairkan Dana'), findsOneWidget);
    expect(find.text('Aturan Bagi Hasil & Pencairan'), findsOneWidget);

    store.setBankAccount(
      myId,
      const VendorBankAccount(bankName: 'BCA', accountNumber: '1234567890', accountHolder: 'Warung Uji'),
    );
    await settle(tester);
    expect(find.text('BCA · 1234567890 · a.n. Warung Uji'), findsOneWidget);

    final don = c.read(appStoreProvider).donationById('DON-2026-084')!;
    final expectedShare = c.read(appStoreProvider).splitOf(don).vendorShare;
    final res = await store.umkmWithdrawFunds(myId, amount: 50000, note: 'Pengajuan uji');
    expect(res.ok, isTrue);
    await settle(tester);
    expect(find.text('Menunggu Transfer Admin'), findsWidgets);

    // Notifikasi Admin mengarah ke /admin/payouts.
    final adminNotif = c.read(appStoreProvider).notifications.firstWhere((n) => n.role == AppRole.admin);
    expect(adminNotif.targetRoute, '/admin/payouts');

    // Berpindah ke Admin dan konfirmasi transfer di halaman Pencairan Vendor.
    c.read(authControllerProvider.notifier).loginDemoAdmin();
    await goTo(tester, c, '/admin/payouts');
    expect(find.text('Perlu Ditransfer (1)'), findsOneWidget);
    expect(find.text('Sudah Ditransfer'), findsOneWidget);

    await tapText(tester, 'Sudah Ditransfer');
    await tester.tap(find.text('Sudah Ditransfer').last);
    await settle(tester);

    expect(find.text('Perlu Ditransfer (0)'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Riwayat Transfer (1)'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Riwayat Transfer (1)'), findsOneWidget);
    expect(c.read(appStoreProvider).walletBalance(myId), expectedShare - 50000);
    expect(c.read(appStoreProvider).walletTransferred(myId), 50000);
  });
}
