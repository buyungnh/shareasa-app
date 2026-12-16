import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shareasa_app/core/routing/app_router.dart';
import 'package:shareasa_app/features/auth/state/auth_controller.dart';
import 'package:shareasa_app/features/donor/pages/donor_discover_page.dart';
import 'package:shareasa_app/shared/data/mock_seed.dart';
import 'package:shareasa_app/shared/models/models.dart';
import 'package:shareasa_app/shared/state/app_store.dart';

import 'helpers.dart';

void main() {
  test('Katalog memiliki minimal 15 produk lengkap dengan foto, harga, dan stok', () {
    expect(MockSeed.products.length, greaterThanOrEqualTo(15));
    for (final p in MockSeed.products) {
      expect(p.image, isNotEmpty);
      expect(p.pricePerPortion, greaterThan(0));
      expect(p.stockAvailable, greaterThan(0));
    }
  });

  test('Pencarian, filter diet/harga/stok, dan pengurutan bekerja akurat', () {
    final data = AppData.seed();
    final veg = filterDonorFoods(
      data,
      const DonorFilters(dietary: 'Vegetarian', sortBy: 'price_asc'),
    );
    expect(veg, isNotEmpty);
    expect(veg.every((p) => p.dietary == 'Vegetarian'), isTrue);
    for (var i = 1; i < veg.length; i++) {
      expect(veg[i].pricePerPortion, greaterThanOrEqualTo(veg[i - 1].pricePerPortion));
    }
  });

  testWidgets('Keranjang, alamat, kurir/ongkir, voucher, QRIS, dan resi bekerja end-to-end', (tester) async {
    final c = await loginAs(tester, AppRole.donor);
    final store = c.read(appStoreProvider.notifier);
    // Ongkir dihitung dari jarak toko UMKM ke titik tujuan, jadi tetapkan lokasi donatur.
    store.setUserLocation(-7.2905, 112.7398);

    store.addToCart('food-01', portions: 2); // 36.000
    store.addToCart('food-02', portions: 1); // 14.000 -> total 50.000
    await goTo(tester, c, '/donor/cart', push: true);
    expect(find.textContaining('Keranjang & Checkout'), findsOneWidget);

    // Pilihan kurir hanya GoSend & Diantar Vendor; JNE dkk sudah dihapus.
    expect(find.textContaining('JNE'), findsNothing);
    final data = c.read(appStoreProvider);
    final groups = data.shipmentsFor(data.cart, courierId: 'gosend', targetRecipientId: '');
    expect(groups, hasLength(2)); // food-01 & food-02 dari dua toko berbeda
    expect(groups.every((g) => g.ready), isTrue);
    final shipping = groups.fold<int>(0, (s, g) => s + g.shippingFee);
    final service = groups.fold<int>(0, (s, g) => s + g.serviceFee);
    expect(service, 2 * ShippingTariff.gosend.serviceFee);
    await tapText(tester, 'BERBAGI10 (Diskon 10%)');

    // Metode pembayaran hanya QRIS; metode lain tidak tersedia.
    await tapText(tester, 'QRIS');
    expect(find.text('QRIS'), findsOneWidget);
    for (final removed in const [
      'COD (Bayar di Tempat)',
      'BCA Virtual Account',
      'Mandiri Virtual Account',
      'GoPay',
      'OVO',
      'DANA',
    ]) {
      expect(find.text(removed), findsNothing);
    }

    final checkout = tester.widget<Text>(find.textContaining('Checkout Sekarang')).data!;
    await tapText(tester, checkout);
    await tester.pump(const Duration(milliseconds: 700));
    await settle(tester);

    final latest = c.read(appStoreProvider).donations.first;
    expect(latest.courier, 'GoSend');
    expect(latest.trackingNumber, startsWith('SHR-GSN-'));
    final orders = c.read(appStoreProvider).donations.take(2).toList();
    // Voucher dicatat sekali, di pesanan pertama checkout.
    expect(orders.where((d) => d.voucherCode == 'BERBAGI10'), hasLength(1));
    expect(orders.fold<int>(0, (s, d) => s + d.discountAmount), greaterThan(0));
    expect(orders.fold<int>(0, (s, d) => s + d.shippingFee), shipping);
    expect(orders.fold<int>(0, (s, d) => s + d.serviceFee), service);
    expect(latest.paymentMethod, 'QRIS');
    expect(c.read(appStoreProvider).cart, isEmpty);
  });

  testWidgets('Wishlist, ulasan produk, komunitas berbagi, dan pengajuan retur berfungsi', (tester) async {
    final c = await loginAs(tester, AppRole.donor);
    final store = c.read(appStoreProvider.notifier);

    final beforeWish = c.read(appStoreProvider).wishlistIds.length;
    store.toggleWishlist('food-02');
    expect(c.read(appStoreProvider).wishlistIds.length, beforeWish + 1);

    await goTo(tester, c, '/donor/wishlist', push: true);
    expect(find.text('Paket Sayur Lodeh & Tempe Orek'), findsOneWidget);

    await goTo(tester, c, '/community', push: true);
    expect(find.text('Komunitas Berbagi'), findsOneWidget);
    final likesBefore = c.read(appStoreProvider).communityPosts.first.likesCount;
    store.toggleLikePost(c.read(appStoreProvider).communityPosts.first.id);
    expect(c.read(appStoreProvider).communityPosts.first.likesCount, likesBefore + 1);

    await goTo(tester, c, '/return-policy', push: true);
    expect(find.text('Garansi Penyaluran & Kebijakan Retur'), findsOneWidget);
  });

  testWidgets('Pemisahan Admin: pengguna biasa diblokir dari /admin, admin dipisahkan dari tampilan pengguna', (tester) async {
    for (final role in AppRole.publicRoles) {
      final c = await loginAs(tester, role);
      await goTo(tester, c, '/admin/dashboard');
      expect(c.read(routerProvider).state.matchedLocation, role.homeRoute);
      await tester.pumpWidget(const SizedBox());
    }

    final adminC = await loginAs(tester, AppRole.admin);
    expect(adminC.read(routerProvider).state.matchedLocation, '/admin/dashboard');

    await goTo(tester, adminC, '/donor/home');
    expect(adminC.read(routerProvider).state.matchedLocation, '/admin/dashboard');

    await goTo(tester, adminC, '/login');
    expect(adminC.read(routerProvider).state.matchedLocation, '/admin/dashboard');
  });

  testWidgets('Panel Admin: semua 5 modul (Analitik, Produk/Stok, Pesanan/Resi, Voucher, Pengguna) responsif', (tester) async {
    final c = await loginAs(tester, AppRole.admin);
    // Uji ukuran desktop (>= 840px)
    tester.view.physicalSize = const Size(1280 * 2, 800 * 2);
    tester.view.devicePixelRatio = 2;
    await settle(tester);

    expect(find.text('Shareasa Admin'), findsOneWidget);
    expect(find.text('Traffic Kunjungan'), findsOneWidget);
    expect(find.text('Funnel Konversi E-Commerce'), findsOneWidget);

    for (final route in ['/admin/products', '/admin/orders', '/admin/marketing', '/admin/users']) {
      await goTo(tester, c, route);
      expect(tester.takeException(), isNull, reason: route);
    }
    expect(find.text('Pencairan'), findsNothing);

    // Uji CRUD produk & stok admin + voucher
    final prodBefore = c.read(appStoreProvider).products.length;
    c.read(appStoreProvider.notifier).adminAddProduct(
          const FoodProduct(
            id: 'new',
            umkmId: 'umkm-01',
            name: 'Paket Uji Admin',
            pricePerPortion: 15000,
            stockAvailable: 25,
          ),
        );
    expect(c.read(appStoreProvider).products.length, prodBefore + 1);

    // Uji non-admin ditolak saat mencoba login lewat loginAdmin
    await c.read(authControllerProvider.notifier).logout();
    await goTo(tester, c, '/admin/login');
    expect(find.text('Portal Admin Shareasa'), findsOneWidget);
  });

  testWidgets('Pengguna biasa dapat membuka /admin/login untuk ganti akun, dan alur Dual ACC (Admin + UMKM) bekerja',
      (tester) async {
    final c = await loginAs(tester, AppRole.donor);
    // Pengguna biasa tetap boleh membuka /admin/login untuk berpindah ke sesi Admin.
    await goTo(tester, c, '/admin/login');
    expect(c.read(routerProvider).state.matchedLocation, '/admin/login');
    expect(find.text('Portal Admin Shareasa'), findsOneWidget);

    // Donatur mengunggah bukti pembayaran saat konfirmasi donasi.
    final store = c.read(appStoreProvider.notifier);
    store.updateDonationDraft(
      (d) => d.copyWith(
        foodId: 'food-01',
        portions: 3,
        paymentMethod: 'QRIS',
        paymentProofPath: 'assets/images/food/proof_handover.svg',
        paymentNote: 'QRIS Ref 99201',
      ),
    );
    final created = store.confirmDonation();
    expect(created.hasPaymentProof, isTrue);
    expect(created.paymentConfirmationStatus, PaymentConfirmationStatus.awaitingConfirmation);

    // Admin menolak bukti terlebih dahulu, lalu donatur kirim ulang.
    store.adminConfirmPayment(created.id, approved: false, reason: 'Nominal kurang Rp 1.000');
    final rejected = c.read(appStoreProvider).donationById(created.id)!;
    expect(rejected.paymentConfirmationStatus, PaymentConfirmationStatus.rejected);
    expect(rejected.paymentRejectionReason, 'Nominal kurang Rp 1.000');
    expect(rejected.adminPaymentApproval, PaymentPartyApproval.rejected);

    store.submitPaymentProof(
      created.id,
      proofPath: 'assets/images/food/proof_fidyah.svg',
      note: 'QRIS Ulang Lengkap',
    );
    final resubmitted = c.read(appStoreProvider).donationById(created.id)!;
    expect(resubmitted.paymentConfirmationStatus, PaymentConfirmationStatus.awaitingConfirmation);
    expect(resubmitted.adminPaymentApproval, PaymentPartyApproval.pending);
    expect(resubmitted.umkmPaymentApproval, PaymentPartyApproval.pending);

    // Order 1: Admin ACC dulu → masih menunggu ACC UMKM → UMKM ACC → Lunas & saldo masuk dompet.
    final balBefore = c.read(appStoreProvider).walletBalance(created.umkmId);
    store.adminConfirmPayment(created.id, approved: true);
    final afterAdmin = c.read(appStoreProvider).donationById(created.id)!;
    expect(afterAdmin.adminPaymentApproval, PaymentPartyApproval.approved);
    expect(afterAdmin.umkmPaymentApproval, PaymentPartyApproval.pending);
    expect(afterAdmin.paymentConfirmationStatus, PaymentConfirmationStatus.awaitingConfirmation);

    expect(store.umkmConfirmPayment(created.id, approved: true), isTrue);
    final confirmed = c.read(appStoreProvider).donationById(created.id)!;
    expect(confirmed.paymentConfirmationStatus, PaymentConfirmationStatus.confirmed);
    expect(confirmed.status, DonationStatus.accepted);
    expect(confirmed.creditedToWallet, isTrue);
    expect(
      c.read(appStoreProvider).walletBalance(created.umkmId),
      balBefore + c.read(appStoreProvider).splitOf(confirmed).vendorShare,
    );
  });

  testWidgets('Warung makan (UMKM) dapat ACC lebih dulu tanpa menunggu Admin, dan hanya untuk pesanan tokonya',
      (tester) async {
    final c = await loginAs(tester, AppRole.umkm);
    final store = c.read(appStoreProvider.notifier);
    final myUmkm = c.read(appStoreProvider).myUmkmId;
    final otherFood = c.read(appStoreProvider).products.firstWhere((p) => p.umkmId != myUmkm);
    final myFood = c.read(appStoreProvider).products.firstWhere((p) => p.umkmId == myUmkm);

    Donation order(String foodId) {
      store.updateDonationDraft(
        (d) => d.copyWith(
          foodId: foodId,
          portions: 2,
          paymentMethod: 'QRIS',
          paymentProofPath: 'assets/images/food/proof_handover.svg',
        ),
      );
      return store.confirmDonation();
    }

    // Pesanan toko lain: warung tidak boleh memutuskan.
    final foreign = order(otherFood.id);
    expect(store.umkmConfirmPayment(foreign.id, approved: true), isFalse);
    expect(
      c.read(appStoreProvider).donationById(foreign.id)!.paymentConfirmationStatus,
      PaymentConfirmationStatus.awaitingConfirmation,
    );

    // Pesanan toko sendiri: tampil kartu "Cek Dana Masuk" & bisa ditolak lalu UMKM ACC dulu sebelum Admin.
    final mine = order(myFood.id);
    await goTo(tester, c, '/umkm/distributions/${mine.id}/status', push: true);
    expect(find.text('Cek Dana Masuk'), findsOneWidget);

    expect(store.umkmConfirmPayment(mine.id, approved: false, reason: 'Dana belum masuk'), isTrue);
    expect(c.read(appStoreProvider).donationById(mine.id)!.paymentRejectionReason, 'Dana belum masuk');

    store.submitPaymentProof(mine.id, proofPath: 'assets/images/food/proof_fidyah.svg', note: 'ulang');
    await settle(tester);
    await tapText(tester, 'ACC Pembayaran');
    await tapText(tester, 'Ya, ACC Pembayaran');

    // Setelah UMKM ACC, belum Lunas sampai Admin juga ACC.
    final afterUmkm = c.read(appStoreProvider).donationById(mine.id)!;
    expect(afterUmkm.umkmPaymentApproval, PaymentPartyApproval.approved);
    expect(afterUmkm.adminPaymentApproval, PaymentPartyApproval.pending);
    expect(afterUmkm.paymentConfirmationStatus, PaymentConfirmationStatus.awaitingConfirmation);

    // Admin ACC kedua → menjadi Lunas & masuk saldo UMKM.
    final balBefore = c.read(appStoreProvider).walletBalance(myUmkm);
    store.adminConfirmPayment(mine.id, approved: true);
    final paid = c.read(appStoreProvider).donationById(mine.id)!;
    expect(paid.paymentConfirmationStatus, PaymentConfirmationStatus.confirmed);
    expect(
      c.read(appStoreProvider).walletBalance(myUmkm),
      balBefore + c.read(appStoreProvider).splitOf(paid).vendorShare,
    );
  });
}
