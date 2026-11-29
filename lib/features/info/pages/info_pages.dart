import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/state/app_store.dart';

/// GEN-05 — Bantuan & FAQ (pencarian + akordeon).
class HelpPage extends ConsumerStatefulWidget {
  const HelpPage({super.key});

  @override
  ConsumerState<HelpPage> createState() => _HelpPageState();
}

class _HelpPageState extends ConsumerState<HelpPage> {
  final _search = TextEditingController();
  final _open = <int>{0};

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final faqs = ref.watch(appStoreProvider.select((s) => s.faqs));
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
                ShButton(
                  label: 'Hubungi Tim Shareasa',
                  icon: Icons.phone_outlined,
                  small: true,
                  onPressed: () => showShModal<void>(
                    context,
                    title: 'Hubungi Dukungan Shareasa',
                    body: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Kontak di bawah masih contoh dari prototipe dan belum aktif. Ganti dengan kontak resmi tim sebelum rilis.',
                          style: AppText.bodySm.secondary,
                        ),
                        const SizedBox(height: 12),
                        const KvRow(label: 'Email (contoh)', value: 'bantuan@shareasa.id'),
                        const KvRow(label: 'WhatsApp (contoh)', value: '+62 811-2233-4455'),
                        const KvRow(label: 'Jam Layanan', value: '08.00 – 20.00 WIB', last: true),
                      ],
                    ),
                    actionsBuilder: (ctx) => [
                      Expanded(child: ShButton(label: 'Tutup', onPressed: () => Navigator.of(ctx).pop())),
                    ],
                  ),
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
            'Dana donasi dan Fidyah disalurkan melalui mitra terverifikasi. Pada versi aplikasi ini pembayaran masih berupa simulasi dan tidak ada dana yang ditarik.',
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
            '3. Penyimpanan Data',
            'Data akun disimpan di layanan Supabase dengan pembatasan akses per pengguna. Pada versi ini, data katalog dan transaksi contoh masih disimpan sementara di perangkat.',
          ),
        ],
      );
}
