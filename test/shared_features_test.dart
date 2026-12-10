import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shareasa_app/core/routing/app_router.dart';
import 'package:shareasa_app/features/auth/state/auth_controller.dart';
import 'package:shareasa_app/shared/models/models.dart';
import 'package:shareasa_app/shared/state/app_store.dart';

import 'helpers.dart';

void main() {
  testWidgets('Notifikasi: disaring per peran, dibuka → terbaca, tandai semua', (tester) async {
    final c = await loginAs(tester, AppRole.umkm);
    await goTo(tester, c, '/notifications', push: true);
    expect(find.text('Semua (2)'), findsOneWidget);
    expect(find.text('Belum Dibaca (2)'), findsOneWidget);

    await tapText(tester, 'Permintaan Donasi Baru Masuk');
    expect(c.read(appStoreProvider).notificationById('notif-03')!.read, isTrue);
    await tapText(tester, 'Lihat Detail Terkait');
    expect(c.read(routerProvider).state.matchedLocation, '/umkm/requests/REQ-2026-206');

    c.read(appStoreProvider.notifier).markAllNotificationsRead(AppRole.umkm);
    expect(c.read(appStoreProvider).unreadNotifications(AppRole.umkm), 0);
    // Notifikasi peran lain tidak ikut berubah.
    expect(c.read(appStoreProvider).unreadNotifications(AppRole.donor), 1);
  });

  testWidgets('Chat: kirim pesan cepat & balasan otomatis demo', (tester) async {
    final c = await loginAs(tester, AppRole.donor);
    await goTo(tester, c, '/chat', push: true);
    expect(find.text('Chat Mitra UMKM'), findsOneWidget);
    await tapText(tester, 'Warung Nasi Ibu Sari');
    expect(c.read(appStoreProvider).chatByTx('DON-2026-084')!.unreadForDonor, 0);

    final before = c.read(appStoreProvider).chatByTx('DON-2026-084')!.messages.length;
    await tester.ensureVisible(find.text('Terima kasih banyak!'));
    await settle(tester);
    await tester.tap(find.text('Terima kasih banyak!'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 1300));
    await settle(tester);
    final msgs = c.read(appStoreProvider).chatByTx('DON-2026-084')!.messages;
    expect(msgs.length, before + 2);
    expect(msgs.last.senderRole, AppRole.umkm);
    expect(msgs.last.text, contains('terima kasih banyak sudah berbagi'));
  });

  testWidgets('Chat: membuat percakapan baru untuk transaksi tanpa chat', (tester) async {
    final c = await loginAs(tester, AppRole.donor);
    await goTo(tester, c, '/chat/DON-2026-079', push: true);
    expect(c.read(appStoreProvider).chatByTx('DON-2026-079'), isNotNull);
    expect(find.textContaining('terima kasih atas transaksi DON-2026-079'), findsOneWidget);
  });

  testWidgets('Profil: edit profil penerima & validasi', (tester) async {
    final c = await loginAs(tester, AppRole.beneficiary);
    await goTo(tester, c, '/beneficiary/profile');
    expect(find.text('Penerima Terverifikasi'), findsOneWidget);
    await tapText(tester, 'Edit Profil');

    await tester.enterText(find.byType(TextFormField).at(0), 'Hendra W');
    await tester.enterText(find.byType(TextFormField).at(4), '6');
    await tapText(tester, 'Simpan Perubahan');
    final p = c.read(appStoreProvider).profileOf(AppRole.beneficiary);
    expect(p.name, 'Hendra W');
    expect(p.householdSize, 6);
  });

  testWidgets('Profil: ganti peran demo lalu keluar', (tester) async {
    final c = await loginAs(tester, AppRole.donor);
    await goTo(tester, c, '/donor/profile');
    await tapText(tester, 'Ganti Peran Demo');
    await tapText(tester, 'Mitra UMKM (Warung Ibu Sari)');
    expect(c.read(authControllerProvider).role, AppRole.umkm);
    expect(c.read(routerProvider).state.matchedLocation, '/umkm/home');

    await tester.pump(const Duration(seconds: 4)); // tunggu toast hilang
    await goTo(tester, c, '/umkm/profile');
    await tapText(tester, 'Keluar dari Akun');
    await tapText(tester, 'Ya, Keluar');
    expect(c.read(authControllerProvider).isLoggedIn, isFalse);
    expect(find.text('Selamat Datang'), findsOneWidget);
  });

  testWidgets('Keluar bisa dari ikon di kepala Profil dan dari Pengaturan', (tester) async {
    final c = await loginAs(tester, AppRole.donor);
    await goTo(tester, c, '/donor/profile');
    await tester.tap(find.byTooltip('Keluar dari Akun'));
    await settle(tester);
    await tapText(tester, 'Ya, Keluar');
    expect(c.read(authControllerProvider).isLoggedIn, isFalse);
    expect(find.text('Selamat Datang'), findsOneWidget);

    await tester.pump(const Duration(seconds: 4)); // tunggu toast hilang
    c.read(authControllerProvider.notifier).loginDemo(AppRole.beneficiary);
    await goTo(tester, c, '/beneficiary/settings');
    await tapText(tester, 'Keluar dari Akun');
    await tapText(tester, 'Ya, Keluar');
    expect(c.read(authControllerProvider).isLoggedIn, isFalse);
    expect(find.text('Selamat Datang'), findsOneWidget);
  });

  testWidgets('Bantuan: pencarian FAQ & halaman legal bisa dibuka tanpa login', (tester) async {
    final c = await pumpShareasa(tester, prefs: {'shareasa_onboarding_seen': true});
    await goTo(tester, c, '/help');
    expect(find.text('Bantuan & FAQ'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'fidyah');
    await settle(tester);
    expect(find.text('Bagaimana perhitungan Fidyah di Shareasa?'), findsOneWidget);
    expect(find.text('Siapa yang dapat menjadi mitra UMKM Shareasa?'), findsNothing);

    await goTo(tester, c, '/terms');
    expect(find.text('1. Penggunaan Platform'), findsOneWidget);
    await goTo(tester, c, '/privacy');
    expect(find.text('1. Data yang Dikumpulkan'), findsOneWidget);
  });

  testWidgets('Semua tab utama setiap peran dapat dibuka tanpa galat', (tester) async {
    for (final role in AppRole.publicRoles) {
      final c = await loginAs(tester, role);
      final tabs = switch (role) {
        AppRole.donor => ['home', 'discover', 'fidyah', 'history', 'profile', 'settings'],
        AppRole.umkm => ['home', 'products', 'requests', 'distributions', 'profile', 'availability', 'history', 'settings'],
        AppRole.beneficiary => ['home', 'catalog', 'history', 'profile', 'search', 'filters', 'settings'],
        AppRole.admin => <String>[],
      };
      for (final t in tabs) {
        await goTo(tester, c, '/${role.path}/$t');
        expect(tester.takeException(), isNull, reason: '/${role.path}/$t');
        expect(find.byType(Scaffold), findsWidgets);
      }
      await tester.pumpWidget(const SizedBox());
    }
  });
}
