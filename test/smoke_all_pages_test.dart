import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shareasa_app/core/routing/app_router.dart';
import 'package:shareasa_app/shared/models/models.dart';
import 'package:shareasa_app/shared/state/app_store.dart';

import 'helpers.dart';

/// Uji asap: buka setiap halaman tiap peran (data contoh) dan pastikan tidak ada
/// galat render (mis. overflow, null check, rute rusak). Dijalankan dua kali:
/// tanpa lokasi pengguna & dengan lokasi (jalur hitung jarak).
void main() {
  List<String> routesFor(AppRole role, AppData d) {
    final umkm = d.umkms.first.id;
    final food = d.products.first.id;
    final donation = d.donations.isEmpty ? null : d.donations.first.id;
    final request = d.requests.isEmpty ? null : d.requests.first.id;
    final shared = <String>[
      '/notifications',
      '/chat',
      if (d.chats.isNotEmpty) '/chat/${d.chats.first.txId}',
      '/directory',
      '/directory?tab=vendors',
      '/map',
      '/map?umkmId=$umkm',
      '/help',
      '/about',
      '/terms',
      '/privacy',
      '/${role.path}/settings',
    ];
    return switch (role) {
      AppRole.donor => [
        '/donor/home',
        '/donor/discover',
        '/donor/cart',
        '/donor/wishlist',
        '/donor/umkms',
        '/donor/fidyah',
        '/donor/fidyah/calculator',
        '/donor/fidyah/pay',
        '/donor/fidyah/summary',
        '/donor/history',
        '/donor/profile',
        '/donor/profile/edit',
        '/donor/food/$food',
        '/donor/umkm/$umkm',
        '/donor/donate/new',
        '/donor/donate/summary',
        '/donor/donate/confirm',
        if (donation != null) ...[
          '/donor/history/$donation',
          '/donor/donation/$donation/status',
          '/donor/donation/$donation/track',
          '/donor/donation/$donation/proof',
          '/donor/receipt?ids=$donation',
        ],
        ...shared,
      ],
      AppRole.umkm => [
        '/umkm/home',
        '/umkm/products',
        '/umkm/products/add',
        '/umkm/requests',
        '/umkm/distributions',
        '/umkm/profile',
        '/umkm/profile/edit',
        '/umkm/availability',
        '/umkm/history',
        '/umkm/wallet',
        '/umkm/analytics',
        if (request != null) '/umkm/requests/$request',
        ...shared,
      ],
      AppRole.beneficiary => [
        '/beneficiary/home',
        '/beneficiary/catalog',
        '/beneficiary/history',
        '/beneficiary/profile',
        '/beneficiary/profile/edit',
        '/beneficiary/search',
        '/beneficiary/filters',
        '/beneficiary/food/$food',
        '/beneficiary/umkm/$umkm',
        '/beneficiary/request/new',
        '/beneficiary/request/summary',
        if (request != null) ...['/beneficiary/request/$request/status', '/beneficiary/request/$request/pickup'],
        ...shared,
      ],
      AppRole.admin => [
        '/admin/dashboard',
        '/admin/products',
        '/admin/orders',
        '/admin/marketing',
        '/admin/payout-settings',
        '/admin/users',
      ],
    };
  }

  for (final (label, size) in [('HP 390×844', const Size(390, 844)), ('HP kecil 360×640', const Size(360, 640))]) {
    for (final withLocation in [false, true]) {
      for (final role in AppRole.values) {
        testWidgets('Semua halaman ${role.name} terbuka tanpa galat ($label, lokasi: $withLocation)', (tester) async {
          final errors = <String>[];
          final oldOnError = FlutterError.onError;
          FlutterError.onError = (details) {
            final msg = details.exceptionAsString();
            // Gambar jaringan (ubin peta / foto) memang gagal di lingkungan tes.
            if (msg.contains('HTTP request failed') || msg.contains('NetworkImage') || msg.contains('statusCode')) {
              return;
            }
            errors.add(msg.split('\n').first);
            FlutterError.dumpErrorToConsole(details, forceReport: true); // detail widget penyebab untuk diagnosis
          };
          addTearDown(() => FlutterError.onError = oldOnError);

          final c = await loginAs(tester, role);
          tester.view.physicalSize = size * 3;
          await settle(tester);
          if (withLocation) {
            // Sekitar ITS, Surabaya.
            c.read(appStoreProvider.notifier).setUserLocation(-7.2819, 112.7949);
            await settle(tester);
          }
          final router = c.read(routerProvider);
          for (final route in routesFor(role, c.read(appStoreProvider))) {
            final before = errors.length;
            router.go(route);
            await settle(tester);
            final ex = tester.takeException();
            if (ex != null) errors.add('$ex');
            for (var i = before; i < errors.length; i++) {
              errors[i] = '$route → ${errors[i]}';
            }
          }
          FlutterError.onError = oldOnError;
          expect(errors, isEmpty, reason: errors.join('\n'));
        });
      }
    }
  }
}
