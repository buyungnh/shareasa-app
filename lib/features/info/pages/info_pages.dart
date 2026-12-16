import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../auth/state/auth_controller.dart';
import '../../../shared/widgets/return_request_sheet.dart';

/// GEN-05 — Bantuan & FAQ (pencarian + akordeon), dikelompokkan per peran.
class HelpPage extends ConsumerStatefulWidget {
  const HelpPage({super.key, this.initialRole});

  /// Peran awal filter FAQ. `null` = ikuti peran akun yang sedang masuk.
  final AppRole? initialRole;

  /// `?role=donor|umkm|beneficiary` → peran.
  static AppRole? roleFromQuery(String? q) =>
      AppRole.publicRoles.where((r) => r.path == q).firstOrNull;

  @override
  ConsumerState<HelpPage> createState() => _HelpPageState();
}

class _HelpPageState extends ConsumerState<HelpPage> {
  final _search = TextEditingController();
  final _open = <int>{0};

  /// `null` = semua pertanyaan.
  late AppRole? _role = () {
    if (widget.initialRole != null) return widget.initialRole;
    final auth = ref.read(authControllerProvider);
    return auth.isLoggedIn && AppRole.publicRoles.contains(auth.role) ? auth.role : null;
  }();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _pick(AppRole? r) => setState(() {
        _role = r;
        _open
          ..clear()
          ..add(0);
      });

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(appStoreProvider.select((s) => s.faqs));
    final faqs = [for (final f in all) if (_role == null || f.isFor(_role!)) f];
    final q = _search.text.trim().toLowerCase();
    final visible = [
      for (var i = 0; i < faqs.length; i++)
        if (q.isEmpty || '${faqs[i].question} ${faqs[i].answer}'.toLowerCase().contains(q)) i,
    ];

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Bantuan & FAQ'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          ShSearchBar(
            controller: _search,
            hint: 'Cari pertanyaan (mis. Fidyah, UMKM)...',
            onChanged: (_) => setState(() {}),
            onClear: () => setState(_search.clear),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (label, r) in [
                  ('Semua', null),
                  ('FAQ Donatur', AppRole.donor),
                  ('FAQ UMKM', AppRole.umkm),
                  ('FAQ Penerima', AppRole.beneficiary),
                ]) ...[
                  ShChip(label: label, active: _role == r, onTap: () => _pick(r)),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (visible.isEmpty)
            const StateBox(
              icon: Icons.help_outline_rounded,
              title: 'Pertanyaan Tidak Ditemukan',
              message: 'Coba kata kunci lain.',
            )
          else
            MenuList(
              children: [
                for (final i in visible)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      InkWell(
                        onTap: () => setState(() => _open.contains(i) ? _open.remove(i) : _open.add(i)),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                          child: Row(
                            children: [
                              Expanded(child: Text(faqs[i].question, style: AppText.body.w700)),
                              const SizedBox(width: 12),
                              AnimatedRotation(
                                turns: _open.contains(i) ? 0.5 : 0,
                                duration: const Duration(milliseconds: 150),
                                child: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.textMuted),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (_open.contains(i))
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                          child: Text(faqs[i].answer, style: AppText.bodySm.secondary.copyWith(height: 1.55)),
                        ),
                    ],
                  ),
              ],
            ),
          const SizedBox(height: 16),
          ShCard(
            soft: true,
            child: Column(
              children: [
                Text('Masih butuh bantuan?', style: AppText.cardTitle),
                const SizedBox(height: 4),
                Text(
                  'Tim dukungan Shareasa siap membantu Donatur, Mitra UMKM, dan Penerima.',
                  style: AppText.caption,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ShButton(
                        label: 'Chat CS WhatsApp',
                        icon: Icons.chat_rounded,
                        small: true,
                        block: true,
                        onPressed: () async {
                          final uri = Uri.parse(
                            'https://wa.me/6281122334455?text=${Uri.encodeComponent('Halo Tim CS Shareasa, saya membutuhkan bantuan terkait transaksi di aplikasi.')}',
                          );
                          try {
                            await launchUrl(uri, mode: LaunchMode.externalApplication);
                          } catch (_) {
                            if (context.mounted) {
                              showShToast(context, 'WhatsApp CS: +62 811-2233-4455', ToastType.normal);
                            }
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ShButton(
                        label: 'Info Kontak',
                        icon: Icons.phone_outlined,
                        variant: ShButtonVariant.secondary,
                        small: true,
                        block: true,
                        onPressed: () => showShModal<void>(
                          context,
                          title: 'Hubungi Dukungan Shareasa',
                          body: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Layanan pelanggan tersedia setiap hari pukul 08.00 – 20.00 WIB.',
                                style: AppText.bodySm.secondary,
                              ),
                              const SizedBox(height: 12),
                              const KvRow(label: 'Email Resmi', value: 'bantuan@shareasa.id'),
                              const KvRow(label: 'WhatsApp CS', value: '+62 811-2233-4455'),
                              const KvRow(label: 'Jam Layanan', value: '08.00 – 20.00 WIB', last: true),
                            ],
                          ),
                          actionsBuilder: (ctx) => [
                            Expanded(child: ShButton(label: 'Tutup', onPressed: () => Navigator.of(ctx).pop())),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// GEN-06 — Tentang Shareasa.
class AboutPage extends ConsumerWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appStoreProvider);
    final portions = data.umkms.fold<int>(0, (s, u) => s + u.totalDistributed);
    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Tentang Shareasa'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          ShCard(
            child: Column(
              children: [
                const AppLogoBox(size: 104, radius: 22, padding: 4, shadow: false),
                const SizedBox(height: 12),
                Text('Shareasa', style: AppText.title),
                const SizedBox(height: 4),
                const StatusBadge('Versi 1.0.0'),
                const SizedBox(height: 12),
                Text(
                  'Shareasa adalah platform berbagi makanan, donasi pangan, pemberdayaan UMKM kuliner lokal, serta penyaluran Fidyah yang transparan dan tepat sasaran.',
                  style: AppText.bodySm.secondary,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: KpiCard(label: 'Mitra UMKM', value: '${data.umkms.length}+ Aktif')),
              const SizedBox(width: 10),
              Expanded(
                child: KpiCard(
                  label: 'Porsi Tersalurkan',
                  value: '${formatNumber(portions)}+',
                  valueColor: AppColors.orange600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ShCard(
            soft: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Misi Kami', style: AppText.cardTitle),
                const SizedBox(height: 8),
                Text(
                  'Mengurangi food waste, menggerakkan ekonomi UMKM kuliner lokal, dan memastikan setiap saudara kita mendapatkan akses makanan bergizi dengan penuh martabat.',
                  style: AppText.bodySm.secondary,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          ShCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.verified_user_outlined, size: 18, color: AppColors.forest700),
                    const SizedBox(width: 8),
                    Expanded(child: Text('Keamanan & Media Sosial Resmi', style: AppText.cardTitle)),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Seluruh komunikasi dilindungi enkripsi HTTPS/TLS (SSL) dan pembatasan akses data berbasis Row-Level Security (RLS).',
                  style: AppText.caption,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ShChip(
                      label: 'Instagram @shareasa.id',
                      active: false,
                      onTap: () => launchUrl(Uri.parse('https://instagram.com'), mode: LaunchMode.externalApplication),
                    ),
                    ShChip(
                      label: 'TikTok @shareasa.id',
                      active: false,
                      onTap: () => launchUrl(Uri.parse('https://tiktok.com'), mode: LaunchMode.externalApplication),
                    ),
                    ShChip(
                      label: 'X @shareasa_id',
                      active: false,
                      onTap: () => launchUrl(Uri.parse('https://x.com'), mode: LaunchMode.externalApplication),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LegalPage extends StatelessWidget {
  const _LegalPage({required this.title, required this.sections});
  final String title;
  final List<(String, String)> sections;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: ShTopBar(title: title),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          ShCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Diperbarui: November 2026', style: AppText.caption),
                for (final (h, body) in sections) ...[
                  const SizedBox(height: 12),
                  Text(h, style: AppText.cardTitle),
                  const SizedBox(height: 4),
                  Text(body, style: AppText.bodySm.secondary),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// GEN-07 — Syarat & Ketentuan.
class TermsPage extends StatelessWidget {
  const TermsPage({super.key});

  @override
  Widget build(BuildContext context) => const _LegalPage(
        title: 'Syarat & Ketentuan',
        sections: [
          (
            '1. Penggunaan Platform',
            'Pengguna wajib memilih peran sesuai peruntukan (Donatur, Mitra UMKM, atau Penerima Manfaat) serta memberikan informasi yang benar.',
          ),
          (
            '2. Standar Makanan UMKM',
            'Mitra UMKM bertanggung jawab atas kehalalan, kebersihan, dan kelayakan konsumsi makanan sesuai batas waktu kedaluwarsa yang dicantumkan.',
          ),
          (
            '3. Donasi & Penyaluran Fidyah',
            'Dana donasi dan Fidyah dibayarkan melalui QRIS resmi Shareasa, diverifikasi oleh Admin berdasarkan bukti pembayaran, lalu disalurkan melalui mitra UMKM terverifikasi.',
          ),
          (
            '4. Etika Pengambilan Makanan',
            'Penerima manfaat diharapkan hadir sesuai slot waktu pengambilan dan menunjukkan kode pengambilan kepada mitra UMKM.',
          ),
        ],
      );
}

/// GEN-08 — Kebijakan Privasi.
class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});

  @override
  Widget build(BuildContext context) => const _LegalPage(
        title: 'Kebijakan Privasi',
        sections: [
          (
            '1. Data yang Dikumpulkan',
            'Kami hanya mengumpulkan data profil dasar (nama, email, nomor kontak, dan alamat) untuk memudahkan koordinasi donasi dan pengambilan makanan.',
          ),
          (
            '2. Perlindungan Identitas Penerima',
            'Identitas penerima manfaat dijaga kerahasiaannya dan hanya dibagikan secara terbatas kepada mitra UMKM tujuan untuk verifikasi kode pengambilan.',
          ),
          (
            '3. Penyimpanan & Keamanan SSL/TLS',
            'Seluruh lalu lintas data antara aplikasi dan server Supabase dilindungi enkripsi SSL/TLS (HTTPS) serta pembatasan akses berbasis Row-Level Security (RLS) sehingga pengguna hanya dapat mengakses data miliknya sendiri.',
          ),
        ],
      );
}

/// GEN-09 — Kebijakan & Pengajuan Retur / Penggantian Paket.
class ReturnPolicyPage extends ConsumerWidget {
  const ReturnPolicyPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appStoreProvider);
    final returns = data.returnRequests;
    final latestOrder = data.donations.firstOrNull;

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Kebijakan & Pengajuan Retur'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          ShCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.verified_user_outlined, size: 20, color: AppColors.forest700),
                    const SizedBox(width: 8),
                    Expanded(child: Text('Garansi Penyaluran & Kebijakan Retur', style: AppText.cardTitle)),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  '1. Penggantian Paket: Jika makanan tidak layak konsumsi atau jumlah porsi kurang, mitra UMKM atau tim Shareasa wajib mengganti dalam 1×24 jam.\n'
                  '2. Pengembalian / Kredit Donasi: Jika penyaluran gagal karena kendala logistik, dana dapat dikonversi menjadi Kredit Donasi atau dikembalikan.\n'
                  '3. Batas Waktu Klaim: Pengajuan retur dapat dikirim maksimal 24 jam setelah waktu penyerahan.',
                  style: AppText.bodySm.secondary.copyWith(height: 1.55),
                ),
                const SizedBox(height: 14),
                ShButton(
                  label: latestOrder == null
                      ? 'Ajukan Retur (Masukkan ID Transaksi)'
                      : 'Ajukan Retur untuk ${latestOrder.id}',
                  icon: Icons.assignment_return_outlined,
                  block: true,
                  onPressed: () => showReturnRequestSheet(
                    context,
                    orderCode: latestOrder?.id ?? 'DON-2026-001',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text('Riwayat Pengajuan Retur (${returns.length})', style: AppText.section),
          const SizedBox(height: 10),
          if (returns.isEmpty)
            const StateBox(
              icon: Icons.check_circle_outline_rounded,
              title: 'Belum Ada Pengajuan Retur',
              message: 'Semua transaksi Anda berjalan dengan lancar.',
            )
          else
            for (final r in returns) ...[
              ShCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text('${r.code} · ${r.orderCode}', style: AppText.caption.w700.forest.num)),
                        StatusBadge(
                          r.status.toUpperCase(),
                          tone: switch (r.status) {
                            'disetujui' || 'selesai' => BadgeTone.success,
                            'ditolak' => BadgeTone.error,
                            _ => BadgeTone.warning,
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(r.reason, style: AppText.bodySm.w700),
                    const SizedBox(height: 2),
                    Text(r.detail, style: AppText.caption),
                    const SizedBox(height: 6),
                    Text('Solusi: ${r.requestedSolution} · ${r.createdAt}', style: AppText.micro.muted),
                    if (r.adminNote.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      ShCard(
                        soft: true,
                        padding: const EdgeInsets.all(10),
                        child: Text('Catatan Admin: ${r.adminNote}', style: AppText.micro.forest),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}
