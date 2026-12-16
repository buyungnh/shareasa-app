import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Status izin notifikasi sistem di perangkat/browser ini.
enum SystemNotificationPermission { granted, denied, notAsked, unsupported }

/// Notifikasi sistem (pop-up Chrome / panel notifikasi Android) lewat
/// flutter_local_notifications, tanpa Firebase. Muncul selama aplikasi terbuka atau
/// berjalan di latar belakang; notifikasi saat aplikasi tertutup total butuh FCM.
class SystemNotifications {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool? _ready;
  int _nextId = 0;

  static const _generalChannel = AndroidNotificationDetails(
    'shareasa_updates_v2',
    'Info Shareasa',
    channelDescription: 'Status donasi, permintaan, fidyah, dan pesan dari Shareasa.',
    importance: Importance.high,
    priority: Priority.high,
    playSound: true,
    sound: RawResourceAndroidNotificationSound('shareasa_notif'),
  );

  static const _orderChannel = AndroidNotificationDetails(
    'shareasa_orders_v2',
    'Pesanan Baru Shareasa',
    channelDescription: 'Peringatan pesanan dan donasi baru untuk mitra UMKM.',
    importance: Importance.max,
    priority: Priority.max,
    playSound: true,
    sound: RawResourceAndroidNotificationSound('shareasa_order'),
  );

  static const _silentChannel = AndroidNotificationDetails(
    'shareasa_silent_v2',
    'Info Shareasa (Senyap)',
    channelDescription: 'Notifikasi Shareasa tanpa suara.',
    importance: Importance.high,
    priority: Priority.high,
    playSound: false,
  );

  bool get _platformSupported =>
      kIsWeb ? WebFlutterLocalNotificationsPlugin.isSupported : defaultTargetPlatform == TargetPlatform.android;

  Future<bool> _init() async {
    if (_ready != null) return _ready!;
    if (!_platformSupported) return _ready = false;
    try {
      final ok = await _plugin.initialize(
        settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
      );
      return _ready = ok ?? false;
    } catch (_) {
      return _ready = false;
    }
  }

  Future<SystemNotificationPermission> permission() async {
    if (!await _init()) return SystemNotificationPermission.unsupported;
    try {
      if (kIsWeb) {
        final web = _plugin.resolvePlatformSpecificImplementation<WebFlutterLocalNotificationsPlugin>();
        return switch (web?.permissionStatus) {
          WebNotificationPermission.granted => SystemNotificationPermission.granted,
          WebNotificationPermission.denied => SystemNotificationPermission.denied,
          null => SystemNotificationPermission.unsupported,
          _ => SystemNotificationPermission.notAsked,
        };
      }
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      final enabled = await android?.areNotificationsEnabled();
      return enabled == true ? SystemNotificationPermission.granted : SystemNotificationPermission.notAsked;
    } catch (_) {
      return SystemNotificationPermission.unsupported;
    }
  }

  /// Minta izin. Di web harus dipanggil dari ketukan tombol pengguna.
  Future<bool> requestPermission() async {
    if (!await _init()) return false;
    try {
      if (kIsWeb) {
        return await _plugin
                .resolvePlatformSpecificImplementation<WebFlutterLocalNotificationsPlugin>()
                ?.requestNotificationsPermission() ??
            false;
      }
      return await _plugin
              .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
              ?.requestNotificationsPermission() ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<void> show(
    String title,
    String body, {
    bool isOrder = false,
    bool playSound = true,
  }) async {
    if (await permission() != SystemNotificationPermission.granted) return;
    final androidDetails = !playSound ? _silentChannel : (isOrder ? _orderChannel : _generalChannel);
    try {
      await _plugin.show(
        id: _nextId++,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: androidDetails,
          iOS: DarwinNotificationDetails(presentSound: playSound),
        ),
      );
    } catch (_) {/* notifikasi di dalam aplikasi tetap ada */}
  }
}

final systemNotificationsProvider = Provider<SystemNotifications>((ref) => SystemNotifications());
