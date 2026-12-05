import 'package:flutter_test/flutter_test.dart';
import 'package:shareasa_app/core/utils/maps.dart';
import 'package:shareasa_app/shared/models/models.dart';
import 'package:shareasa_app/shared/state/app_store.dart';

import 'helpers.dart';

void main() {
  test('Kunci kota dari teks lokasi profil', () {
    expect(AppData.cityKey('Wonokromo, Surabaya'), 'surabaya');
    expect(AppData.cityKey('Surabaya Timur'), 'surabaya');
    expect(AppData.cityKey('Kota Bandung'), 'bandung');
    expect(AppData.cityKey('Buahbatu, Bandung'), 'bandung');
    expect(AppData.cityKey(''), '');
    expect(AppData.cityLabel('wonokromo, surabaya'), 'Surabaya');
  });

  test('Tautan Google Maps resmi tanpa API key', () {
    final route = GoogleMaps.route(destination: GoogleMaps.coords(-7.25, 112.75));
    expect(route.host, 'www.google.com');
    expect(route.path, '/maps/dir/');
    expect(route.queryParameters, {'api': '1', 'destination': '-7.25,112.75', 'travelmode': 'driving'});
    final withOrigin = GoogleMaps.route(origin: 'Warung A, Surabaya', destination: '-7.2,112.7');
    expect(withOrigin.queryParameters['origin'], 'Warung A, Surabaya');
    expect(GoogleMaps.place('Toko Kurma, Surabaya').queryParameters, {'api': '1', 'query': 'Toko Kurma, Surabaya'});
  });

  testWidgets('Donatur di Surabaya hanya melihat UMKM Surabaya; bila belum ada, tampil pesan & arahan Direktori',
      (tester) async {
    final c = await loginAs(tester, AppRole.donor);
    final data = c.read(appStoreProvider);
    // Data contoh berlokasi di Bandung.
    expect(data.productsIn('Buahbatu, Bandung'), isNotEmpty);
    expect(data.productsIn('Wonokromo, Surabaya'), isEmpty);
    expect(data.umkmsIn(''), data.umkms, reason: 'tanpa kota → tidak difilter');

    c.read(appStoreProvider.notifier).setDonorCity('Wonokromo, Surabaya');
    await settle(tester);
    expect(find.text('Belum Ada Mitra UMKM di Surabaya'), findsOneWidget);
    await tapText(tester, 'Lihat Vendor di Direktori');
    expect(find.text('47 vendor ditemukan'), findsOneWidget);
  });
}
