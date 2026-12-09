import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shareasa_app/app.dart';
import 'package:shareasa_app/core/routing/app_router.dart';
import 'package:shareasa_app/core/services/providers.dart';
import 'package:shareasa_app/features/auth/state/auth_controller.dart';
import 'package:shareasa_app/shared/models/models.dart';

/// Menjalankan aplikasi lengkap di ukuran ponsel 390×844 (tanpa Supabase).
Future<ProviderContainer> pumpShareasa(
  WidgetTester tester, {
  Map<String, Object> prefs = const {},
  List<Override> overrides = const [],
}) async {
  await initializeDateFormatting('id_ID');
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();

  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(sp),
      supabaseClientProvider.overrideWithValue(null),
      ...overrides,
    ],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const ShareasaApp()),
  );
  await settle(tester);
  return container;
}

/// Seperti `pumpAndSettle`, tapi tetap lanjut bila ada animasi berulang
/// (mis. titik "LIVE" yang berdenyut di halaman pelacakan).
Future<void> settle(WidgetTester tester) async {
  try {
    await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 3));
  } on FlutterError {
    await tester.pump(const Duration(milliseconds: 500));
  }
}

final _verticalScrollable = find.byWidgetPredicate(
  (w) => w is Scrollable && (w.axisDirection == AxisDirection.down || w.axisDirection == AxisDirection.up),
);

/// Gulir (bila perlu) lalu ketuk widget teks pertama yang cocok.
Future<void> tapText(WidgetTester tester, String text) async {
  // Selesaikan dulu animasi yang tertunda (mis. gulir otomatis ke kolom yang baru diketik),
  // supaya tidak menimpa posisi gulir di bawah.
  await settle(tester);
  final finder = find.text(text);
  final candidates = _verticalScrollable.evaluate().toList();
  if (finder.evaluate().isEmpty && candidates.isNotEmpty) {
    // Pilih area gulir terbesar (halaman), bukan Scrollable milik TextField multi-baris.
    double heightOf(Element e) => (e.renderObject as RenderBox?)?.size.height ?? 0;
    candidates.sort((a, b) => heightOf(b).compareTo(heightOf(a)));
    // Geser posisi gulir langsung, bukan lewat gestur seret: seretan di tengah layar bisa
    // tertangkap TextField multi-baris sehingga halaman tidak ikut bergulir.
    final position = ((candidates.first as StatefulElement).state as ScrollableState).position;
    Future<void> scan() async {
      while (finder.evaluate().isEmpty && position.pixels < position.maxScrollExtent) {
        position.jumpTo((position.pixels + 250).clamp(0, position.maxScrollExtent));
        await tester.pump();
      }
    }

    await scan();
    if (finder.evaluate().isEmpty) {
      position.jumpTo(0);
      await tester.pump();
      await scan();
    }
  }
  // Gulir ke tengah layar: di tepi atas/bawah target bisa tertutup bilah judul atau toast.
  await Scrollable.ensureVisible(tester.element(finder.first), alignment: 0.5);
  await settle(tester);
  await tester.tap(finder.first);
  await settle(tester);
}

/// Masuk sebagai demo [role] lalu buka beranda peran tersebut.
Future<ProviderContainer> loginAs(WidgetTester tester, AppRole role) async {
  final c = await pumpShareasa(tester, prefs: {'shareasa_onboarding_seen': true});
  if (role == AppRole.admin) {
    c.read(authControllerProvider.notifier).loginDemoAdmin();
  } else {
    c.read(authControllerProvider.notifier).loginDemo(role);
  }
  c.read(routerProvider).go(role.homeRoute);
  await settle(tester);
  return c;
}

/// Buka rute langsung (seperti deep link).
Future<void> goTo(WidgetTester tester, ProviderContainer c, String location, {bool push = false}) async {
  final r = c.read(routerProvider);
  push ? r.push(location) : r.go(location);
  await settle(tester);
}
