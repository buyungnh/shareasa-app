import 'package:flutter_test/flutter_test.dart';
import 'package:shareasa_app/core/utils/maps.dart';
import 'package:shareasa_app/shared/data/surabaya_directory.dart';
import 'package:shareasa_app/shared/models/models.dart';
import 'package:shareasa_app/shared/state/app_store.dart';

import 'helpers.dart';

void main() {
  test('Kunci kota dari teks lokasi profil', () {
    expect(AppData.cityKey('Wonokromo, Surabaya'), 'surabaya');
    expect(AppData.cityKey('Surabaya Timur'), 'surabaya');
    expect(AppData.cityKey('Kota Malang'), 'malang');
    expect(AppData.cityKey(''), '');
    expect(AppData.cityLabel('wonokromo, surabaya'), 'Surabaya');
    expect(SurabayaDirectory.districts, hasLength(31));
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

  testWidgets('Daftar UMKM difilter per kota profil; kota tanpa mitra menampilkan pesan', (tester) async {
    final c = await loginAs(tester, AppRole.donor);
    final data = c.read(appStoreProvider);
    // Scope aplikasi Surabaya: semua data contoh berlokasi di Surabaya.
    expect(data.profileOf(AppRole.donor).city, endsWith('Surabaya'));
    expect(data.umkms.every((u) => u.area.endsWith('Surabaya')), isTrue);
    expect(data.productsIn('Wonokromo, Surabaya'), isNotEmpty);
    expect(data.umkmsIn('Surabaya Timur'), data.umkms);
    expect(data.productsIn('Kota Malang'), isEmpty);
    expect(data.umkmsIn(''), data.umkms, reason: 'tanpa kota → tidak difilter');
    expect(find.text('Belum Ada Mitra UMKM di Surabaya'), findsNothing);

    c.read(appStoreProvider.notifier).setDonorCity('Kota Malang');
    await settle(tester);
    expect(find.text('Belum Ada Mitra UMKM di Malang'), findsOneWidget);
  });
}
