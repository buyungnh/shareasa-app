import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/location_service.dart';
import '../../core/widgets/widgets.dart';
import '../state/app_store.dart';

/// Ajakan memakai lokasi GPS pengguna agar jarak ke tiap UMKM tampil ("1,2 km"),
/// seperti aplikasi pesan-antar. Setelah aktif, berubah jadi baris kecil "Perbarui".
class UserLocationBanner extends ConsumerStatefulWidget {
  const UserLocationBanner({super.key, this.padding = const EdgeInsets.fromLTRB(16, 12, 16, 0)});

  final EdgeInsets padding;

  @override
  ConsumerState<UserLocationBanner> createState() => _UserLocationBannerState();
}

class _UserLocationBannerState extends ConsumerState<UserLocationBanner> {
  bool _loading = false;

  Future<void> _locate() async {
    setState(() => _loading = true);
    try {
      final loc = await ref.read(locationServiceProvider).current();
      ref.read(appStoreProvider.notifier).setUserLocation(loc.lat, loc.lng);
      if (mounted) showShToast(context, 'Lokasi aktif. Jarak ke UMKM diperbarui.', ToastType.success);
    } on LocationFailure catch (e) {
      if (mounted) showShToast(context, e.message, ToastType.error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = ref.watch(appStoreProvider.select((d) => d.userLocation)) != null;
    return Padding(
      padding: widget.padding,
      child: active
          ? Row(
              children: [
                const Icon(Icons.my_location_rounded, size: 16, color: AppColors.forest700),
                const SizedBox(width: 6),
                Expanded(child: Text('Jarak dihitung dari lokasimu saat ini', style: AppText.caption)),
                ShTextLink('Perbarui', style: AppText.caption, onTap: _loading ? () {} : _locate),
              ],
            )
          : ShCard(
              soft: true,
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  const IconBox(icon: Icons.near_me_outlined),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Aktifkan lokasi untuk melihat jarak ke UMKM dan mengurutkan yang terdekat.',
                      style: AppText.caption,
                    ),
                  ),
                  const SizedBox(width: 8),
                  ShButton(label: 'Gunakan Lokasi', small: true, loading: _loading, onPressed: _locate),
                ],
              ),
            ),
    );
  }
}
