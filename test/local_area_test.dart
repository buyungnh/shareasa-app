import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shareasa_app/core/utils/geo.dart';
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

  test('Jarak haversine & format seperti aplikasi pesan-antar', () {
    // Tugu Pahlawan → Stasiun Gubeng kira-kira 2,6 km garis lurus.
    final km = distanceKm(-7.2459, 112.7378, -7.2650, 112.7520);
    expect(km, inInclusiveRange(2.4, 2.8));
    expect(formatDistance(0.8456), '850 m');
    expect(formatDistance(1.234), '1,2 km');
    expect(formatDistance(12.6), '13 km');
    expect(formatDistanceOrNull(null), isNull);
  });

  test('Jarak UMKM dari lokasi GPS; toko tanpa koordinat tidak diberi jarak', () {
    final data = AppData.seed();
    expect(data.umkms.every((u) => u.distanceKm == null), isTrue, reason: 'tanpa lokasi pengguna');
    final near = data.withUserLocation(-7.3210, 112.7750);
    final u1 = near.umkmById('umkm-01')!;
    expect(u1.distanceKm, lessThan(0.2));
    expect(near.umkms.every((u) => u.distanceKm != null), isTrue);
    final noCoords = AppData.umkmsWithDistance([const Umkm(id: 'x', name: 'Tanpa Lokasi')], near.userLocation);
    expect(noCoords.single.distanceKm, isNull);
  });

  testWidgets('Penjual menyimpan lokasi toko → koordinat & jarak toko ikut berubah', (tester) async {
    final c = await loginAs(tester, AppRole.umkm);
    final store = c.read(appStoreProvider.notifier);
    store.setUserLocation(-7.2650, 112.7520);
    store.updateProfile(AppRole.umkm, (p) => p.copyWith(storeLat: -7.2655, storeLng: 112.7525));
    final u = c.read(appStoreProvider).umkmById('umkm-01')!;
    expect((u.lat, u.lng), (-7.2655, 112.7525));
    expect(u.distanceKm, lessThan(0.2));
  });

  test('Templat koordinat vendor untuk tim berisi 47 vendor', () {
    final rows = File('docs/vendor_koordinat.csv').readAsLinesSync();
    expect(rows.first, 'id,nama,kategori,latitude,longitude');
    expect(rows.skip(1).where((r) => r.trim().isNotEmpty), hasLength(SurabayaDirectory.vendors.length));
  });
}
