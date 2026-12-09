import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/widgets.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/widgets/profile_avatar.dart';
import '../../../core/utils/formatters.dart';
import '../../profile/pages/profile_pages.dart';

/// ADMIN-05 — Manajemen Mitra UMKM, Pengguna, & Moderasi Ulasan/Komunitas.
class AdminUsersPage extends ConsumerStatefulWidget {
  const AdminUsersPage({super.key});

  @override
  ConsumerState<AdminUsersPage> createState() => _AdminUsersPageState();
}

class _AdminUsersPageState extends ConsumerState<AdminUsersPage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appStoreProvider);
    final store = ref.read(appStoreProvider.notifier);

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: ShTopBar(
        title: 'Mitra, Pengguna & Moderasi',
        back: false,
        dark: true,
        actions: [
          ShIconButton(
            icon: Icons.logout_rounded,
            style: ShIconButtonStyle.glass,
            iconSize: 18,
            tooltip: 'Keluar Admin',
            onTap: () => confirmLogout(context, ref),
          ),
        ],
      ),
      body: Column(
        children: [
          ShUnderlineTabs(
            labels: [
              'UMKM (${data.umkms.length})',
              'Pengguna (${data.adminUsers.length})',
              'Moderasi (${data.reviews.length + data.communityPosts.length})',
            ],
            index: _tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
          Expanded(
            child: switch (_tab) {
              0 => ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                  itemCount: data.umkms.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final u = data.umkms[i];
                    return ShCard(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          FoodImage(u.image, width: 52, height: 52, radius: AppRadius.md),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(u.name, style: AppText.bodySm.w700, maxLines: 1, overflow: TextOverflow.ellipsis),
                                Text('${u.area} · ★ ${u.rating}', style: AppText.caption),
                                const SizedBox(height: 4),
                                StatusBadge(
                                  u.verified ? 'Terverifikasi' : 'Belum Terverifikasi',
                                  tone: u.verified ? BadgeTone.success : BadgeTone.warning,
                                ),
                              ],
                            ),
                          ),
                          ShToggle(
                            value: u.verified,
                            onChanged: (_) {
                              store.adminToggleUmkmVerified(u.id);
                              showShToast(context, 'Status verifikasi ${u.name} diperbarui.');
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),
              1 => data.adminUsers.isEmpty
                  ? const SingleChildScrollView(
                      child: StateBox(
                        icon: Icons.people_outline_rounded,
                        title: 'Belum Ada Daftar Pengguna',
                        message: 'Data akun terdaftar akan tampil di sini.',
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                      itemCount: data.adminUsers.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        final u = data.adminUsers[i];
                        return ShCard(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              ProfileAvatar(initials: initialsOf(u.name), size: 44),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(u.name, style: AppText.bodySm.w700),
                                    Text('${u.email} · ${u.role.label}', style: AppText.caption),
                                    const SizedBox(height: 4),
                                    StatusBadge(
                                      u.verified ? 'Terverifikasi' : 'Belum Verifikasi',
                                      tone: u.verified ? BadgeTone.success : BadgeTone.neutral,
                                    ),
                                  ],
                                ),
                              ),
                              ShToggle(
                                value: u.verified,
                                onChanged: (_) {
                                  store.adminToggleUserVerified(u.id);
                                  showShToast(context, 'Status pengguna ${u.name} diperbarui.');
                                },
                              ),
                            ],
                          ),
                        );
                      },
                    ),
              _ => ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                  children: [
                    Text('Ulasan Produk (${data.reviews.length})', style: AppText.section),
                    const SizedBox(height: 8),
                    for (final rev in data.reviews) ...[
                      ShCard(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${rev.authorName} · ★ ${rev.rating}', style: AppText.bodySm.w700),
                                  const SizedBox(height: 2),
                                  Text(rev.comment, style: AppText.caption),
                                ],
                              ),
                            ),
                            ShIconButton(
                              icon: Icons.delete_outline_rounded,
                              color: AppColors.error,
                              style: ShIconButtonStyle.soft,
                              iconSize: 18,
                              onTap: () {
                                store.adminDeleteReview(rev.id);
                                showShToast(context, 'Ulasan dihapus.');
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    const SizedBox(height: 14),
                    Text('Postingan Komunitas (${data.communityPosts.length})', style: AppText.section),
                    const SizedBox(height: 8),
                    for (final post in data.communityPosts) ...[
                      ShCard(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(post.title, style: AppText.bodySm.w700),
                                  Text('${post.authorName} · ${post.tag}', style: AppText.micro.muted),
                                  const SizedBox(height: 2),
                                  Text(post.body, style: AppText.caption, maxLines: 2, overflow: TextOverflow.ellipsis),
                                ],
                              ),
                            ),
                            ShIconButton(
                              icon: Icons.delete_outline_rounded,
                              color: AppColors.error,
                              style: ShIconButtonStyle.soft,
                              iconSize: 18,
                              onTap: () {
                                store.adminDeleteCommunityPost(post.id);
                                showShToast(context, 'Postingan dihapus.');
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ],
                ),
            },
          ),
        ],
      ),
    );
  }
}
