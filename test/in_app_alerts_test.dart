import 'package:flutter_test/flutter_test.dart';
import 'package:shareasa_app/core/routing/app_router.dart';
import 'package:shareasa_app/shared/models/models.dart';
import 'package:shareasa_app/shared/state/app_store.dart';
import 'package:shareasa_app/shared/state/in_app_alerts.dart';

import 'helpers.dart';

void main() {
  testWidgets('UMKM: order baru masuk memunculkan pop-up "PESANAN BARU" yang bisa dibuka', (tester) async {
    final c = await loginAs(tester, AppRole.umkm);
    expect(find.text('PESANAN BARU'), findsNothing);

    // Order baru (permintaan penerima manfaat) masuk ke warung.
    final req = c.read(appStoreProvider.notifier).submitFoodRequest();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('PESANAN BARU'), findsOneWidget);
    // Judulnya tampil di pop-up dan juga di kotak "Pesanan Masuk" dasbor.
    expect(find.text('Permintaan Makanan Baru Masuk'), findsNWidgets(2));
    expect(find.text('Ketuk untuk lihat pesanan'), findsOneWidget);

    await tester.tap(find.text('Ketuk untuk lihat pesanan'));
    await settle(tester);
    expect(c.read(inAppAlertProvider), isNull);
    expect(c.read(routerProvider).state.matchedLocation, '/umkm/requests/${req.id}');
  });

  testWidgets('Pop-up hilang sendiri setelah beberapa detik', (tester) async {
    final c = await loginAs(tester, AppRole.umkm);
    c.read(appStoreProvider.notifier).submitFoodRequest();
    await tester.pump();
    expect(c.read(inAppAlertProvider), isNotNull);
    await tester.pump(const Duration(seconds: 6));
    await settle(tester);
    expect(c.read(inAppAlertProvider), isNull);
  });

  testWidgets('Donatur: notifikasi miliknya sendiri tidak muncul sebagai pop-up pesanan', (tester) async {
    final c = await loginAs(tester, AppRole.donor);
    // Order untuk UMKM dibuat saat yang login donatur → bukan untuk akun ini.
    c.read(appStoreProvider.notifier).submitFoodRequest();
    await tester.pump();
    expect(c.read(inAppAlertProvider), isNull);
    expect(find.text('PESANAN BARU'), findsNothing);
  });

  testWidgets('Semua akun: chat baru dari pihak lain memunculkan pop-up "PESAN BARU"', (tester) async {
    final c = await loginAs(tester, AppRole.donor);
    c.read(appStoreProvider.notifier).sendChatMessage('DON-2026-084', AppRole.umkm, 'Pesanan sedang kami kemas ya Kak');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('PESAN BARU'), findsOneWidget);
    expect(find.text('Pesan Baru dari Warung Nasi Ibu Sari'), findsOneWidget);
    expect(find.text('Pesanan sedang kami kemas ya Kak'), findsOneWidget);

    await tester.tap(find.text('Ketuk untuk membalas'));
    await settle(tester);
    expect(c.read(inAppAlertProvider), isNull);
    expect(c.read(routerProvider).state.matchedLocation, '/chat/DON-2026-084');
  });

  testWidgets('Chat: pesan sendiri & pesan di ruang chat yang sedang dibuka tidak memunculkan pop-up', (tester) async {
    final c = await loginAs(tester, AppRole.umkm);
    final store = c.read(appStoreProvider.notifier);

    store.sendChatMessage('DON-2026-084', AppRole.umkm, 'Pesan dari saya sendiri');
    await tester.pump();
    expect(c.read(inAppAlertProvider), isNull);

    c.read(routerProvider).push('/chat/DON-2026-084');
    await settle(tester);
    store.sendChatMessage('DON-2026-084', AppRole.donor, 'Terima kasih warung!');
    await tester.pump();
    expect(c.read(inAppAlertProvider), isNull);
    expect(find.text('PESAN BARU'), findsNothing);
  });

  testWidgets('Penerima manfaat juga mendapat pop-up chat baru dari UMKM', (tester) async {
    final c = await loginAs(tester, AppRole.beneficiary);
    c.read(appStoreProvider.notifier).sendChatMessage(
          'REQ-2026-205',
          AppRole.umkm,
          'Halo, makanannya sudah siap diambil',
          channel: ChatChannelType.umkmBeneficiary,
        );
    await tester.pump();
    final alert = c.read(inAppAlertProvider);
    expect(alert?.kind, InAppAlertKind.chat);
    expect(alert?.body, 'Halo, makanannya sudah siap diambil');
    expect(alert?.route, '/chat/REQ-2026-205?channel=umkm_beneficiary');
  });
}
