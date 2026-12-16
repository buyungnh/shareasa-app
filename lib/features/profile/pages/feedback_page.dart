import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/widgets.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../../shared/widgets/transaction_feedback.dart';
import '../../auth/state/auth_controller.dart';

/// Rating & Laporan Saya — ulasan yang diterima/diberikan dan status laporan.
class FeedbackCenterPage extends ConsumerStatefulWidget {
  const FeedbackCenterPage({super.key});

  @override
  ConsumerState<FeedbackCenterPage> createState() => _FeedbackCenterPageState();
}

class _FeedbackCenterPageState extends ConsumerState<FeedbackCenterPage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(authControllerProvider.select((a) => a.role));
    final data = ref.watch(appStoreProvider);
    final received = data.ratingsReceived(role);
    final given = data.ratingsGiven(role);
    final reports = data.reportsBy(role);
    final avg = AppData.averageStars(received);

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Rating & Laporan Saya'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          ShCard(
            child: Row(
              children: [
                Column(
                  children: [
                    Text(avg == 0 ? '-' : avg.toStringAsFixed(1), style: AppText.title.forest.num),
                    StarRow(stars: avg, size: 14),
                  ],
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Rating Anda sebagai ${roleNoun(role)}', style: AppText.label),
                      const SizedBox(height: 2),
                      Text(
                        received.isEmpty
                            ? 'Belum ada rating. Selesaikan transaksi untuk mendapat penilaian.'
                            : 'Dari ${received.length} penilaian setelah transaksi selesai.',
                        style: AppText.caption,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (i, label) in [
                  (0, 'Diterima (${received.length})'),
                  (1, 'Diberikan (${given.length})'),
                  (2, 'Laporan Saya (${reports.length})'),
                ]) ...[
                  ShChip(label: label, active: _tab == i, onTap: () => setState(() => _tab = i)),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          ...switch (_tab) {
            0 => received.isEmpty
                ? [const StateBox(icon: Icons.star_outline_rounded, title: 'Belum Ada Rating', message: 'Rating dari pihak lain akan tampil di sini.')]
                : [for (final r in received) _RatingTile(rating: r, incoming: true)],
            1 => given.isEmpty
                ? [const StateBox(icon: Icons.rate_review_outlined, title: 'Belum Memberi Rating', message: 'Beri rating dari halaman detail transaksi yang sudah selesai.')]
                : [for (final r in given) _RatingTile(rating: r, incoming: false)],
            _ => reports.isEmpty
                ? [const StateBox(icon: Icons.flag_outlined, title: 'Belum Ada Laporan', message: 'Laporan yang Anda kirim ke Admin akan tampil di sini.')]
                : [for (final r in reports) ReportTile(report: r)],
          },
        ],
      ),
    );
  }
}

class _RatingTile extends StatelessWidget {
  const _RatingTile({required this.rating, required this.incoming});
  final TransactionRating rating;
  final bool incoming;

  @override
  Widget build(BuildContext context) {
    final r = rating;
    final who = incoming ? '${r.fromName} · ${roleNoun(r.fromRole)}' : 'Untuk ${r.toName} · ${roleNoun(r.toRole)}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ShCard(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(who, style: AppText.label, maxLines: 1, overflow: TextOverflow.ellipsis)),
                StarRow(stars: r.stars, size: 14),
              ],
            ),
            const SizedBox(height: 2),
            Text('${r.txId} · ${r.createdAt}', style: AppText.micro.muted),
            if (r.review.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('"${r.review}"', style: AppText.caption.copyWith(fontStyle: FontStyle.italic)),
            ],
            if (r.tags.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [for (final t in r.tags) StatusBadge(t, tone: BadgeTone.neutral)],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

BadgeTone reportTone(ReportStatus s) => switch (s) {
      ReportStatus.submitted => BadgeTone.warning,
      ReportStatus.reviewing => BadgeTone.info,
      ReportStatus.resolved => BadgeTone.success,
      ReportStatus.rejected => BadgeTone.neutral,
    };

/// Satu laporan (dipakai juga di panel Admin lewat [trailing]).
class ReportTile extends StatelessWidget {
  const ReportTile({super.key, required this.report, this.showReporter = false, this.trailing});
  final UserReport report;
  final bool showReporter;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final r = report;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ShCard(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(r.id, style: AppText.caption.w700.num)),
                StatusBadge(r.status.label, tone: reportTone(r.status)),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Terlapor: ${r.reportedName} (${roleNoun(r.reportedRole)})',
              style: AppText.label,
            ),
            if (showReporter)
              Text('Pelapor: ${r.reporterName} (${roleNoun(r.reporterRole)})', style: AppText.caption),
            Text('${r.category} · ${r.txId} · ${r.createdAt}', style: AppText.micro.muted),
            const SizedBox(height: 6),
            Text(r.description, style: AppText.caption.withColor(AppColors.textPrimary)),
            if (r.adminNote.isNotEmpty) ...[
              const SizedBox(height: 8),
              ShCard(
                soft: true,
                padding: const EdgeInsets.all(10),
                child: Text('Catatan Admin: ${r.adminNote}', style: AppText.caption),
              ),
            ],
            if (trailing != null) ...[
              const SizedBox(height: 10),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}
