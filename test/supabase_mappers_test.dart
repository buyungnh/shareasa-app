import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shareasa_app/shared/data/supabase_mappers.dart';
import 'package:shareasa_app/shared/data/supabase_repository.dart';
import 'package:shareasa_app/shared/models/models.dart';
import 'package:shareasa_app/shared/state/app_store.dart';

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  test('Status donasi bolak-balik aplikasi ↔ database', () {
    for (final s in DonationStatus.values) {
      expect(DbMap.donationStatusFromDb(DbMap.donationStatusToDb(s)), s);
    }
    // Nilai lama tabel `orders` tetap terbaca.
    expect(DbMap.donationStatusFromDb('dibayar'), DonationStatus.accepted);
  });

  test('Status permintaan bolak-balik aplikasi ↔ database', () {
    for (final s in RequestStatus.values) {
      expect(DbMap.requestStatusFromDb(DbMap.requestStatusToDb(s)), s);
    }
  });

  test('Baris umkm & products lama (tanpa kolom baru) tetap terbaca', () {
    final u = DbMap.umkm({
      'id': 'bf316718',
      'nama_umkm': 'Warung Berkah',
      'kategori': 'Makanan',
      'alamat': 'Surabaya',
      'no_hp': null,
    });
    expect(u.name, 'Warung Berkah');
    expect(u.area, 'Surabaya');
    expect(u.image, startsWith('assets/'));

    final p = DbMap.product({
      'id': 'p1',
      'umkm_id': 'bf316718',
      'nama_produk': 'Nasi Pecel',
      'harga': 12000,
    });
    expect(p.pricePerPortion, 12000);
    expect(p.isAvailable, isTrue);
    expect(p.category, 'Nasi Box');
  });

  test('Produk → kolom database', () {
    const p = FoodProduct(id: 'x', umkmId: 'u', name: 'Roti', pricePerPortion: 9000, stockAvailable: 4);
    final row = DbMap.productToDb(p);
    expect(row['nama_produk'], 'Roti');
    expect(row['harga'], 9000);
    expect(row['stok'], 4);
    expect(row['foto_url'], isNull, reason: 'aset bawaan tidak dikirim sebagai URL');
  });

  test('Baris orders → Donation memakai kode sebagai id & membaca linimasa/bukti', () {
    final d = DbMap.donation({
      'id': '0c9d…',
      'kode': 'DON-2026-418273',
      'jenis': 'makanan',
      'mode': 'sponsor_umkm',
      'umkm_id': 'u1',
      'nama_makanan': 'Nasi Ayam',
      'nama_donatur': 'Budi',
      'jumlah': 5,
      'total_harga': 90000,
      'status': 'disalurkan',
      'status_bayar': 'simulasi',
      'linimasa': [
        {'key': 'pending', 'label': 'Donasi Diterima', 'desc': '-', 'time': '08:00', 'done': true, 'current': false},
      ],
      'progres_lokasi': 4,
      'diterima_oleh': 'Pak RT',
      'rating': 5,
      'created_at': '2026-11-29T01:00:00Z',
    }, umkms: {'u1': const Umkm(id: 'u1', name: 'Warung A')});
    expect(d.id, 'DON-2026-418273');
    expect(d.status, DonationStatus.completed);
    expect(d.umkmName, 'Warung A');
    expect(d.isSimulated, isTrue);
    expect(d.timeline.single.done, isTrue);
    expect(d.liveTracking!.progressStep, 4);
    expect(d.proof!.receivedBy, 'Pak RT');
    expect(d.proof!.rating, 5);
  });

  test('UUID v4 produk baru berformat benar & unik', () {
    final a = SupabaseRepository.newUuid();
    final b = SupabaseRepository.newUuid();
    expect(a, matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
    expect(a, isNot(b));
  });

  test('Akun UMKM asli memakai data toko dari server, bukan data contoh', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final store = DbMap.umkm({
      'id': 'toko-1',
      'nama_umkm': 'Warung Uji',
      'jam_buka': '08:00 - 20:00',
      'area': 'Bandung',
      'alamat': 'Jl. Uji 1',
      'kategori': 'Masakan Rumahan',
      'halal': true,
    });
    container.read(appStoreProvider.notifier).applyRemote(
          RemoteSnapshot(
            umkms: [store],
            products: const [],
            donations: const [],
            requests: const [],
            chats: const [],
            notifications: const [],
            orderIdByCode: const {},
            requestIdByCode: const {},
            myUmkmId: 'toko-1',
          ),
          AppRole.umkm,
        );
    final p = container.read(appStoreProvider).profileOf(AppRole.umkm);
    expect(p.storeName, 'Warung Uji');
    expect(p.openHours, '08:00 - 20:00');
    expect(p.city, 'Bandung');
    expect(p.umkmId, 'toko-1');
    expect(p.halalCertified, isTrue);
  });

  test('Update profil UMKM menyinkronkan foto profil ke data toko (POV donatur)', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final store = container.read(appStoreProvider.notifier);
    final myUmkmId = container.read(appStoreProvider).myUmkmId;

    const remoteUrl = 'https://obthnjnaaftzzrsywtqk.supabase.co/storage/v1/object/public/profile-pictures/u1/a.png';
    store.updateProfile(
      AppRole.umkm,
      (p) => p.copyWith(avatarUrl: remoteUrl),
      sync: false,
    );
    expect(container.read(appStoreProvider).umkmById(myUmkmId)!.image, remoteUrl);

    store.updateProfile(
      AppRole.umkm,
      (p) => p.copyWith(clearAvatar: true),
      sync: false,
    );
    expect(container.read(appStoreProvider).umkmById(myUmkmId)!.image, startsWith('assets/'));
  });
}
