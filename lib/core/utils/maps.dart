import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/widgets.dart';

/// Tautan Google Maps resmi (https://developers.google.com/maps/documentation/urls),
/// tanpa API key: membuka aplikasi Google Maps bila terpasang, atau web Google Maps.
abstract final class GoogleMaps {
  /// Titik/alamat di peta. [query] bisa "lat,lng" atau teks alamat.
  static Uri place(String query) =>
      Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': query});

  /// Rute ke [destination]. Tanpa [origin], Google Maps memakai lokasi pengguna saat ini (GPS).
  static Uri route({String? origin, required String destination}) => Uri.https('www.google.com', '/maps/dir/', {
        'api': '1',
        'origin': ?origin,
        'destination': destination,
        'travelmode': 'driving',
      });

  static String coords(double lat, double lng) => '$lat,$lng';

  static Future<void> open(BuildContext context, Uri uri) async {
    var ok = false;
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok && context.mounted) {
      showShToast(context, 'Google Maps tidak bisa dibuka di perangkat ini.', ToastType.error);
    }
  }
}

/// Tombol "Buka di Google Maps" yang dipakai di beberapa halaman.
class GoogleMapsButton extends StatelessWidget {
  const GoogleMapsButton({super.key, required this.uri, this.label = 'Buka di Google Maps', this.small = false});

  final Uri uri;
  final String label;
  final bool small;

  @override
  Widget build(BuildContext context) => ShButton(
        label: label,
        icon: Icons.map_outlined,
        variant: ShButtonVariant.outline,
        small: small,
        block: true,
        onPressed: () => GoogleMaps.open(context, uri),
      );
}
