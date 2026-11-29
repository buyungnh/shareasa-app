import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shareasa_app/app.dart';
import 'package:shareasa_app/core/services/providers.dart';

/// Menjalankan aplikasi lengkap di ukuran ponsel 390×844 (tanpa Supabase).
Future<ProviderContainer> pumpShareasa(
  WidgetTester tester, {
  Map<String, Object> prefs = const {},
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
    ],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const ShareasaApp()),
  );
  await tester.pumpAndSettle();
  return container;
}

/// Ketuk widget pertama yang cocok lalu tunggu animasi selesai.
Future<void> tapText(WidgetTester tester, String text) async {
  final finder = find.text(text).first;
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}
