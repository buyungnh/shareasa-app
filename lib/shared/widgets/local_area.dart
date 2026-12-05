import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/widgets.dart';
import '../state/app_store.dart';

/// Ditampilkan bila belum ada mitra UMKM di kota pengguna (daftar difilter per kota profil).
class NoLocalUmkmBox extends StatelessWidget {
  const NoLocalUmkmBox({super.key, required this.location});

  /// Lokasi profil, mis. "Wonokromo, Surabaya".
  final String location;

  @override
  Widget build(BuildContext context) {
    final city = AppData.cityLabel(location);
    final isSurabaya = AppData.cityKey(location) == 'surabaya';
    return StateBox(
      icon: Icons.storefront_outlined,
      title: 'Belum Ada Mitra UMKM di $city',
      message: isSurabaya
          ? 'Belum ada penjual di $city yang bergabung di Shareasa. Lihat dulu vendor UMKM '
              '$city di Direktori.'
          : 'Belum ada penjual di $city yang bergabung di Shareasa. Coba lagi nanti atau ganti wilayah.',
      actionLabel: isSurabaya ? 'Lihat Vendor di Direktori' : null,
      onAction: isSurabaya ? () => context.push('/directory?tab=vendors') : null,
    );
  }
}
