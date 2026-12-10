import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/routing/app_router.dart';
import 'core/theme/app_theme.dart';
import 'shared/data/chat_realtime.dart';
import 'shared/data/notification_realtime.dart';
import 'shared/data/presence_realtime.dart';
import 'shared/data/sync_service.dart';

final scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

class ShareasaApp extends ConsumerWidget {
  const ShareasaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Muat katalog UMKM & menu publik dari Supabase saat aplikasi dibuka.
    ref.watch(publicCatalogBootstrapProvider);
    // Notifikasi & chat baru dari Supabase (Realtime) → perbarui data & tampilan langsung.
    ref.watch(notificationRealtimeProvider);
    ref.watch(chatRealtimeProvider);
    // Status Online/Offline vendor (Realtime) & tanda aktif dari aplikasi penjual.
    ref.watch(presenceRealtimeProvider);
    ref.watch(storeHeartbeatProvider);

    // Galat sinkronisasi Supabase → snackbar global.
    ref.listen(syncErrorProvider, (_, message) {
      if (message == null) return;
      scaffoldMessengerKey.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text(message, style: AppText.bodySm.w600.white),
          ),
        );
      ref.read(syncErrorProvider.notifier).clear();
    });

    return MaterialApp.router(
      title: 'Shareasa',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: scaffoldMessengerKey,
      theme: AppTheme.lightTheme,
      routerConfig: ref.watch(routerProvider),
      locale: const Locale('id', 'ID'),
      supportedLocales: const [Locale('id', 'ID'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    );
  }
}
