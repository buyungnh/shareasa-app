import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/widgets.dart';
import '../../../shared/models/models.dart';
import '../state/auth_controller.dart';

const _roleInfo = {
  AppRole.donor: (
    'Donatur',
    'Donasikan paket makanan UMKM, pantau penyaluran, dan tunaikan Fidyah.',
    Icons.card_giftcard_rounded,
    AppColors.tileAmber,
  ),
  AppRole.umkm: (
    'Mitra UMKM',
    'Kelola katalog makanan, ketersediaan porsi, dan permintaan donasi masuk.',
    Icons.storefront_outlined,
    AppColors.tileMint,
  ),
  AppRole.beneficiary: (
    'Penerima Manfaat',
    'Temukan makanan layak konsumsi terdekat, ajukan permintaan, dan ambil di lokasi.',
    Icons.favorite_border_rounded,
    AppColors.tileRose,
  ),
};

/// AUTH-06 — Pilih Peran.
class RoleSelectPage extends ConsumerStatefulWidget {
  const RoleSelectPage({super.key});

  @override
  ConsumerState<RoleSelectPage> createState() => _RoleSelectPageState();
}

class _RoleSelectPageState extends ConsumerState<RoleSelectPage> {
  late AppRole _chosen = ref.read(authControllerProvider).role;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Pilih Peran Anda'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Bagaimana Anda ingin menggunakan Shareasa?', style: AppText.title),
            const SizedBox(height: 4),
            Text(
              'Setiap peran memiliki dasbor dan fitur khusus sesuai kebutuhan Anda.',
              style: AppText.bodySm.secondary,
            ),
            const SizedBox(height: 16),
            for (final role in AppRole.values) ...[
              OptionCard(
                selected: _chosen == role,
                alignTop: true,
                onTap: () => setState(() => _chosen = role),
                leading: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: _roleInfo[role]!.$4,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: AppShadows.xs,
                  ),
                  child: Icon(_roleInfo[role]!.$3, size: 22, color: AppColors.forest700),
                ),
                title: _roleInfo[role]!.$1,
                subtitle: _roleInfo[role]!.$2,
              ),
              const SizedBox(height: 12),
            ],
            const SizedBox(height: 12),
            ShButton(
              label: 'Lanjut Lengkapi Profil',
              block: true,
              trailingIcon: Icons.arrow_forward_rounded,
              onPressed: () {
                ref.read(authControllerProvider.notifier).chooseRole(_chosen);
                context.push('/profile-setup');
              },
            ),
          ],
        ),
      ),
    );
  }
}
