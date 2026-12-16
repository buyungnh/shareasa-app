import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shareasa_app/shared/models/models.dart';
import 'package:shareasa_app/shared/state/app_store.dart';
import 'package:shareasa_app/shared/widgets/cards.dart';

import 'helpers.dart';

void main() {
  testWidgets('Donatur: Cari Warung UMKM dari Jelajahi, cari nama/area, & hasil kosong', (tester) async {
    final c = await loginAs(tester, AppRole.donor);
    await goTo(tester, c, '/donor/discover');
    await tester.tap(find.byKey(const ValueKey('open-umkm-search')));
    await settle(tester);
    expect(find.text('Cari Warung UMKM'), findsOneWidget);

    final umkms = c.read(appStoreProvider).umkms;
    final target = umkms.first;
    final other = umkms.firstWhere((u) => !u.name.contains(target.name) && !target.name.contains(u.name));

    final field = find.descendant(of: find.byKey(const ValueKey('umkm-search')), matching: find.byType(TextField));
    await tester.enterText(field, target.name);
    await settle(tester);
    expect(find.widgetWithText(UmkmListCard, target.name), findsWidgets);
    expect(find.widgetWithText(UmkmListCard, other.name), findsNothing);

    await tester.enterText(field, 'zzzz-tidak-ada');
    await settle(tester);
    expect(find.text('Warung Tidak Ditemukan'), findsOneWidget);
  });

  testWidgets('UMKM: cari pesanan di Manajemen Distribusi berdasarkan kode', (tester) async {
    final c = await loginAs(tester, AppRole.umkm);
    final data = c.read(appStoreProvider);
    final mine = data.donations.where((d) => d.umkmId == data.myUmkmId && d.isActive).toList();
    expect(mine, isNotEmpty);
    await goTo(tester, c, '/umkm/distributions');

    final field = find.descendant(
      of: find.byKey(const ValueKey('umkm-distribution-search')),
      matching: find.byType(TextField),
    );
    await tester.enterText(field, mine.first.id);
    await settle(tester);
    expect(find.byType(DonationRow), findsOneWidget);

    await tester.enterText(field, 'zzzz-tidak-ada');
    await settle(tester);
    expect(find.text('Tidak Ditemukan'), findsOneWidget);
    expect(find.byType(DonationRow), findsNothing);
  });
}
