import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/formatters.dart';
import '../../core/widgets/widgets.dart';
import '../../features/auth/state/auth_controller.dart';
import '../models/models.dart';
import '../state/app_store.dart';

/// Bintang rating kecil (hanya tampilan).
class StarRow extends StatelessWidget {
  const StarRow({super.key, required this.stars, this.size = 16});
  final num stars;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var n = 1; n <= 5; n++)
          Icon(
            n <= stars.round() ? Icons.star_rounded : Icons.star_outline_rounded,
            size: size,
            color: n <= stars.round() ? AppColors.orange500 : AppColors.brown200,
          ),
      ],
    );
  }
}

/// Kartu "Rating & Laporan" pada detail transaksi: untuk setiap pihak lain dalam
/// transaksi, pengguna bisa memberi rating (setelah selesai) atau melaporkannya.
class TransactionFeedbackCard extends ConsumerWidget {
  const TransactionFeedbackCard({super.key, required this.txId, this.viewer});
  final String txId;

  /// Peran yang menilai. `null` = peran akun yang sedang masuk.
  final AppRole? viewer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppRole role = viewer ?? ref.watch(authControllerProvider).role;
    if (role == AppRole.admin) return const SizedBox.shrink();
    final data = ref.watch(appStoreProvider);
    final ctx = data.feedbackContext(txId, role);
    if (ctx == null || ctx.parties.isEmpty) return const SizedBox.shrink();

    return ShCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const IconBox(icon: Icons.star_outline_rounded, bg: AppColors.tileAmber, fg: AppColors.orange600, size: 34, iconSize: 18),
              const SizedBox(width: 10),
              Expanded(child: Text('Rating & Laporan', style: AppText.cardTitle)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            ctx.completed
                ? 'Transaksi selesai. Beri penilaian agar Shareasa tetap terpercaya.'
                : 'Rating bisa diberikan setelah transaksi selesai. Ada masalah? Laporkan ke Admin.',
            style: AppText.caption,
          ),
          for (final p in ctx.parties) ...[
            const Divider(height: 20),
            _PartyRow(
              txId: txId,
              viewer: role,
              party: p,
              completed: ctx.completed,
              rating: data.ratingFor(txId, role, p.role),
              openReport: data.openReportFor(txId, role, p.role),
            ),
          ],
        ],
      ),
    );
  }
}

class _PartyRow extends StatelessWidget {
  const _PartyRow({
    required this.txId,
    required this.viewer,
    required this.party,
    required this.completed,
    required this.rating,
    required this.openReport,
  });

  final String txId;
  final AppRole viewer;
  final FeedbackParty party;
  final bool completed;
  final TransactionRating? rating;
  final UserReport? openReport;

  @override
  Widget build(BuildContext context) {
    final r = rating;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            InitialsAvatar(initials: initialsOf(party.name), size: 36),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(party.name, style: AppText.label, maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(roleNoun(party.role), style: AppText.micro.muted),
                ],
              ),
            ),
            if (r != null) StarRow(stars: r.stars),
          ],
        ),
        if (r != null && r.review.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text('"${r.review}"', style: AppText.caption.copyWith(fontStyle: FontStyle.italic)),
        ],
        const SizedBox(height: 10),
        Row(
          children: [
            if (completed)
              Expanded(
                child: ShButton(
                  key: ValueKey('rate-${party.role.name}'),
                  label: r == null ? 'Beri Rating' : 'Ubah Rating',
                  icon: Icons.star_rounded,
                  variant: r == null ? ShButtonVariant.primary : ShButtonVariant.secondary,
                  small: true,
                  block: true,
                  onPressed: () => showRatingSheet(context, txId: txId, viewer: viewer, party: party, initial: r),
                ),
              ),
            if (completed) const SizedBox(width: 8),
            Expanded(
              child: openReport != null
                  ? Center(child: StatusBadge('Dilaporkan · ${openReport!.status.label}', tone: BadgeTone.warning))
                  : ShButton(
                      key: ValueKey('report-${party.role.name}'),
                      label: 'Laporkan',
                      icon: Icons.flag_outlined,
                      variant: ShButtonVariant.ghost,
                      small: true,
                      block: true,
                      onPressed: () => showReportSheet(context, txId: txId, viewer: viewer, party: party),
                    ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Lembar beri rating untuk [party].
Future<void> showRatingSheet(
  BuildContext context, {
  required String txId,
  required AppRole viewer,
  required FeedbackParty party,
  TransactionRating? initial,
}) async {
  final saved = await showShSheet<bool>(
    context,
    title: 'Beri Rating ${roleNoun(party.role)}',
    builder: (_) => _RatingForm(txId: txId, viewer: viewer, party: party, initial: initial),
  );
  if (saved == true && context.mounted) {
    showShToast(context, 'Terima kasih! Rating Anda tersimpan.', ToastType.success);
  }
}

class _RatingForm extends ConsumerStatefulWidget {
  const _RatingForm({required this.txId, required this.viewer, required this.party, this.initial});
  final String txId;
  final AppRole viewer;
  final FeedbackParty party;
  final TransactionRating? initial;

  @override
  ConsumerState<_RatingForm> createState() => _RatingFormState();
}

class _RatingFormState extends ConsumerState<_RatingForm> {
  late int _stars = widget.initial?.stars ?? 5;
  late final Set<String> _tags = {...?widget.initial?.tags};
  late final _review = TextEditingController(text: widget.initial?.review ?? '');

  static const _labels = ['', 'Sangat Buruk', 'Kurang', 'Cukup', 'Baik', 'Sangat Baik'];

  @override
  void dispose() {
    _review.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.party.name, style: AppText.section, textAlign: TextAlign.center),
        Text('Transaksi ${widget.txId}', style: AppText.caption, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var n = 1; n <= 5; n++)
              IconButton(
                key: ValueKey('star-$n'),
                tooltip: '$n bintang',
                onPressed: () => setState(() => _stars = n),
                icon: Icon(
                  n <= _stars ? Icons.star_rounded : Icons.star_outline_rounded,
                  size: 34,
                  color: n <= _stars ? AppColors.orange500 : AppColors.brown200,
                ),
              ),
          ],
        ),
        Text(_labels[_stars], style: AppText.label.copyWith(color: AppColors.orange600), textAlign: TextAlign.center),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final t in ratingTagsFor(widget.party.role))
              ShChip(
                label: t,
                active: _tags.contains(t),
                onTap: () => setState(() => _tags.contains(t) ? _tags.remove(t) : _tags.add(t)),
              ),
          ],
        ),
        const SizedBox(height: 12),
        ShTextField(
          label: 'Ulasan (opsional)',
          controller: _review,
          hint: 'Ceritakan pengalaman Anda...',
          maxLines: 3,
          minLines: 3,
        ),
        const SizedBox(height: 16),
        ShButton(
          key: const ValueKey('submit-rating'),
          label: widget.initial == null ? 'Kirim Rating' : 'Perbarui Rating',
          block: true,
          onPressed: () {
            ref.read(appStoreProvider.notifier).submitRating(
                  txId: widget.txId,
                  from: widget.viewer,
                  to: widget.party,
                  stars: _stars,
                  review: _review.text,
                  tags: _tags.toList(),
                );
            Navigator.of(context).pop(true);
          },
        ),
      ],
    );
  }
}

/// Lembar laporkan [party] ke Admin.
Future<void> showReportSheet(
  BuildContext context, {
  required String txId,
  required AppRole viewer,
  required FeedbackParty party,
}) async {
  final code = await showShSheet<String>(
    context,
    title: 'Laporkan ${roleNoun(party.role)}',
    builder: (_) => _ReportForm(txId: txId, viewer: viewer, party: party),
  );
  if (code != null && context.mounted) {
    showShToast(context, 'Laporan $code terkirim. Admin akan meninjaunya.', ToastType.success);
  }
}

class _ReportForm extends ConsumerStatefulWidget {
  const _ReportForm({required this.txId, required this.viewer, required this.party});
  final String txId;
  final AppRole viewer;
  final FeedbackParty party;

  @override
  ConsumerState<_ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends ConsumerState<_ReportForm> {
  final _formKey = GlobalKey<FormState>();
  final _desc = TextEditingController();
  String? _category;
  bool _missingCategory = false;

  @override
  void dispose() {
    _desc.dispose();
    super.dispose();
  }

  void _submit() {
    setState(() => _missingCategory = _category == null);
    if (!_formKey.currentState!.validate() || _category == null) return;
    final report = ref.read(appStoreProvider.notifier).submitReport(
          txId: widget.txId,
          from: widget.viewer,
          against: widget.party,
          category: _category!,
          description: _desc.text,
        );
    Navigator.of(context).pop(report.id);
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Melaporkan ${widget.party.name} pada transaksi ${widget.txId}.',
            style: AppText.caption,
          ),
          const SizedBox(height: 12),
          Text('Apa masalahnya?', style: AppText.label),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in reportCategoriesFor(widget.party.role))
                ShChip(
                  label: c,
                  active: _category == c,
                  onTap: () => setState(() {
                    _category = c;
                    _missingCategory = false;
                  }),
                ),
            ],
          ),
          if (_missingCategory) ...[
            const SizedBox(height: 6),
            Text('Pilih salah satu kategori.', style: AppText.caption.copyWith(color: AppColors.error)),
          ],
          const SizedBox(height: 12),
          ShTextField(
            key: const ValueKey('report-description'),
            label: 'Kronologi',
            controller: _desc,
            hint: 'Jelaskan apa yang terjadi (min. 10 karakter)...',
            maxLines: 4,
            minLines: 4,
            validator: (v) => (v ?? '').trim().length < 10 ? 'Jelaskan minimal 10 karakter.' : null,
          ),
          const SizedBox(height: 10),
          ShCard(
            soft: true,
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                const Icon(Icons.shield_outlined, size: 18, color: AppColors.forest700),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Identitas Anda dirahasiakan. Laporan palsu dapat membuat akun Anda dibatasi.',
                    style: AppText.caption,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          ShButton(
            key: const ValueKey('submit-report'),
            label: 'Kirim Laporan',
            icon: Icons.flag_rounded,
            variant: ShButtonVariant.danger,
            block: true,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}

/// Info escrow untuk Donatur: uang ditahan Shareasa dan baru diteruskan ke UMKM
/// setelah pesanan sampai ke penerima.
class EscrowNotice extends StatelessWidget {
  const EscrowNotice({super.key, required this.donation});
  final Donation donation;

  @override
  Widget build(BuildContext context) {
    final d = donation;
    if (d.status == DonationStatus.cancelled ||
        d.paymentConfirmationStatus != PaymentConfirmationStatus.confirmed) {
      return const SizedBox.shrink();
    }
    final released = d.status == DonationStatus.completed;
    return ShCard(
      color: released ? AppColors.successBg : AppColors.sage100,
      borderColor: Colors.transparent,
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            released ? Icons.verified_outlined : Icons.lock_outline_rounded,
            size: 20,
            color: released ? AppColors.success : AppColors.forest700,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  released ? 'Dana Diteruskan ke UMKM' : 'Dana Ditahan Aman oleh Shareasa',
                  style: AppText.label,
                ),
                const SizedBox(height: 2),
                Text(
                  released
                      ? 'Pesanan sudah sampai ke penerima, sehingga pembayaran Anda diteruskan ke ${d.umkmName}.'
                      : 'Pembayaran Anda masuk ke rekening Shareasa dan baru diteruskan ke ${d.umkmName} '
                          'setelah makanan sampai ke penerima.',
                  style: AppText.caption,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
