import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/widgets.dart';
import '../models/models.dart';
import '../state/app_store.dart';

/// Lencana 🟢 Online / ⚪ Offline sebuah toko UMKM.
class UmkmOnlineBadge extends StatelessWidget {
  const UmkmOnlineBadge({super.key, required this.umkm, this.small = false});

  final Umkm umkm;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final online = umkm.isActiveNow;
    final color = online ? AppColors.success : AppColors.textMuted;
    final dot = small ? 7.0 : 8.0;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: small ? 6 : 8, vertical: small ? 2 : 3),
      decoration: BoxDecoration(
        color: online ? AppColors.successBg : AppColors.cream50,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: online ? AppColors.success.withValues(alpha: 0.35) : AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: dot, height: dot, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          SizedBox(width: small ? 4 : 5),
          Text(
            online ? 'Online' : 'Offline',
            style: AppText.micro.copyWith(color: color, fontWeight: FontWeight.w700, fontSize: small ? 10 : 11),
          ),
        ],
      ),
    );
  }
}

/// Kartu tombol Buka (Online) / Tutup (Offline) toko di beranda penjual.
class StoreOnlineSwitch extends ConsumerWidget {
  const StoreOnlineSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(appStoreProvider.select((d) => d.umkmById(d.myUmkmId)));
    if (store == null) return const SizedBox.shrink();
    final online = store.isOnline;
    return ShCard(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      color: online ? AppColors.sage50 : null,
      borderColor: online ? AppColors.sage400 : null,
      child: Row(
        children: [
          IconBox(
            icon: online ? Icons.storefront_rounded : Icons.store_mall_directory_outlined,
            bg: online ? AppColors.forest700 : AppColors.sage100,
            fg: online ? AppColors.white : AppColors.forest700,
            size: 38,
            iconSize: 19,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(online ? 'Toko Online' : 'Toko Offline', style: AppText.bodySm.w700),
                Text(
                  online
                      ? 'Donatur melihat tokomu aktif & bisa langsung chat.'
                      : 'Nyalakan agar donatur tahu tokomu sedang melayani.',
                  style: AppText.caption,
                ),
              ],
            ),
          ),
          Switch(
            value: online,
            activeThumbColor: AppColors.white,
            activeTrackColor: AppColors.forest700,
            onChanged: (v) {
              ref.read(appStoreProvider.notifier).setStoreOnline(v);
              showShToast(
                context,
                v ? 'Toko sekarang Online.' : 'Toko sekarang Offline.',
                v ? ToastType.success : ToastType.normal,
              );
            },
          ),
        ],
      ),
    );
  }
}
