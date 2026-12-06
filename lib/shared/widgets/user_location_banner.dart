import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/services/location_service.dart';
import '../../core/widgets/widgets.dart';
import '../../features/map/pages/umkm_map_page.dart';
import '../state/app_store.dart';

/// Ajakan memakai lokasi GPS pengguna agar jarak ke tiap UMKM tampil ("1,2 km"),
/// seperti aplikasi pesan-antar. Juga menyediakan pintasan ke Peta UMKM & titik kampus
/// Surabaya Timur (ITS / UNAIR) untuk perangkat tanpa GPS.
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

  void _pickLocation() {
    showShSheet<void>(
      context,
      title: 'Pilih Titik Lokasi',
      builder: (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Aktifkan GPS atau pilih titik sekitar kampus Surabaya Timur untuk melihat jarak ke UMKM terdekat.',
            style: AppText.caption,
          ),
          const SizedBox(height: 12),
          ShButton(
            label: 'Gunakan GPS Saat Ini',
            icon: Icons.my_location_rounded,
            block: true,
            onPressed: () {
              Navigator.of(ctx).pop();
              _locate();
            },
          ),
          const SizedBox(height: 12),
          for (final p in surabayaLocationPresets) ...[
            OptionCard(
              selected: false,
              leading: const IconBox(icon: Icons.school_outlined, size: 34, iconSize: 18),
              title: p.label,
              subtitle: '${p.lat.toStringAsFixed(4)}, ${p.lng.toStringAsFixed(4)}',
              onTap: () {
                Navigator.of(ctx).pop();
                ref.read(appStoreProvider.notifier).setUserLocation(p.lat, p.lng);
                showShToast(context, 'Titik lokasi disetel ke ${p.label}.', ToastType.success);
              },
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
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
                ShTextLink('Ganti', style: AppText.caption, onTap: _loading ? () {} : _pickLocation),
                const SizedBox(width: 10),
                ShTextLink('Peta', style: AppText.caption, onTap: () => context.push('/map')),
              ],
            )
          : ShCard(
              soft: true,
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const IconBox(icon: Icons.near_me_outlined),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Aktifkan lokasi untuk melihat jarak ke UMKM dan mengurutkan yang terdekat.',
                          style: AppText.caption,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: ShButton(
                          label: 'Gunakan Lokasi',
                          icon: Icons.my_location_rounded,
                          small: true,
                          block: true,
                          loading: _loading,
                          onPressed: _pickLocation,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ShButton(
                          label: 'Buka Peta UMKM',
                          icon: Icons.map_outlined,
                          variant: ShButtonVariant.secondary,
                          small: true,
                          block: true,
                          onPressed: () => context.push('/map'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }
}
