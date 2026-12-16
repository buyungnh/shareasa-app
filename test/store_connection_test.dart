import 'package:flutter_test/flutter_test.dart';
import 'package:shareasa_app/shared/data/supabase_repository.dart';
import 'package:shareasa_app/shared/models/models.dart';
import 'package:shareasa_app/shared/state/app_store.dart';

import 'helpers.dart';

/// Data server: hanya warung yang tertaut ke akun UMKM (`owner_id`) yang bisa menerima
/// pesanan. Tanpa akun, pesanan & notifikasinya tidak sampai ke warung mana pun.
void main() {
  testWidgets('Pesanan hanya ke warung yang terhubung akun UMKM; fidyah memilih warung terhubung', (tester) async {
    final c = await loginAs(tester, AppRole.donor);
    final store = c.read(appStoreProvider.notifier);
    final before = c.read(appStoreProvider);

    // Data demo (tanpa pemilik sama sekali): semua warung tetap bisa dipesan.
    expect(before.usesStoreAccounts, isFalse);
    expect(before.umkms.every(before.acceptsOrders), isTrue);

    // Simulasikan data server: hanya warung milik food-01 yang punya akun.
    final linked = before.umkmById(before.foodById('food-01')!.umkmId)!;
    final other = before.products.firstWhere((p) => p.umkmId != linked.id && p.isAvailable);
    store.applyRemote(
      RemoteSnapshot(
        umkms: [for (final u in before.umkms) u.id == linked.id ? u.copyWith(ownerId: 'owner-1') : u],
        products: before.products,
        donations: before.donations,
        requests: before.requests,
        chats: before.chats,
        notifications: before.notifications,
        orderIdByCode: const {},
        requestIdByCode: const {},
      ),
      AppRole.donor,
    );
    final data = c.read(appStoreProvider);
    expect(data.usesStoreAccounts, isTrue);
    expect(data.foodAcceptsOrders('food-01'), isTrue);
    expect(data.foodAcceptsOrders(other.id), isFalse);

    // Keranjang menolak menu warung tanpa akun & checkout-nya terblokir dengan alasan jelas.
    expect(store.addToCart(other.id), isFalse);
    expect(store.addToCart('food-01'), isTrue);
    final groups = data.shipmentsFor(
      [CartItem(productId: other.id)],
      courierId: 'gosend',
      targetRecipientId: '',
    );
    expect(groups.single.ready, isFalse);
    expect(groups.single.problem, contains('belum terhubung'));

    // Donasi sponsor langsung ke warung tanpa akun ditolak (tidak diam-diam "berhasil").
    store.startSponsorDraft(other.id);
    expect(() => store.confirmDonation(), throwsStateError);

    // Fidyah: warung acak hanya dari yang terhubung; draf lama yang menunjuk warung
    // tanpa akun dialihkan saat konfirmasi.
    expect(store.fidyahUmkmCandidates().every((u) => u.hasOwner), isTrue);
    store.updateFidyahDraft((f) => f.copyWith(umkmId: other.umkmId));
    final fidyah = store.confirmFidyah();
    expect(fidyah.umkmId, linked.id);
  });
}
