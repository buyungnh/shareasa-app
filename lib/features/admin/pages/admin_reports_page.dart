import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/widgets.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../../profile/pages/feedback_page.dart';

/// Panel Admin — Laporan pengguna (Donatur, UMKM, Penerima) & tindak lanjutnya.
class AdminReportsPage extends ConsumerStatefulWidget {
  const AdminReportsPage({super.key});

  @override
  ConsumerState<AdminReportsPage> createState() => _AdminReportsPageState();
}

class _AdminReportsPageState extends ConsumerState<AdminReportsPage> {
  bool _openOnly = true;

  Future<void> _act(UserReport r, ReportStatus status) async {
    final note = TextEditingController(text: r.adminNote);
    final ok = await showShModal<bool>(
      context,
      title: 'Ubah Status: ${status.label}',
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('${r.id} · ${r.reportedName}', style: AppText.caption),
          const SizedBox(height: 12),
          ShTextField(label: 'Catatan untuk pelapor (opsional)', controller: note, maxLines: 3, minLines: 2),
        ],
      ),
      actionsBuilder: (ctx) => [
        Expanded(
          child: ShButton(label: 'Batal', variant: ShButtonVariant.ghost, onPressed: () => Navigator.of(ctx).pop()),
        ),
        const SizedBox(width: 8),
        Expanded(child: ShButton(label: 'Simpan', onPressed: () => Navigator.of(ctx).pop(true))),
      ],
    );
    final text = note.text.trim();
    note.dispose();
    if (ok != true || !mounted) return;
    ref.read(appStoreProvider.notifier).adminUpdateReport(r.id, status, note: text);
    showShToast(context, 'Laporan ${r.id}: ${status.label}.', ToastType.success);
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(appStoreProvider.select((s) => s.reports));
    final list = _openOnly ? all.where((r) => r.status.isOpen).toList() : all;
    final open = all.where((r) => r.status.isOpen).length;

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Laporan Pengguna'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          Row(
            children: [
              Expanded(child: KpiCard(label: 'Perlu Ditindak', value: '$open', icon: Icons.flag_outlined)),
              const SizedBox(width: 10),
              Expanded(child: KpiCard(label: 'Total Laporan', value: '${all.length}', icon: Icons.inbox_outlined)),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              ShChip(label: 'Perlu Ditindak', active: _openOnly, onTap: () => setState(() => _openOnly = true)),
              const SizedBox(width: 8),
              ShChip(label: 'Semua', active: !_openOnly, onTap: () => setState(() => _openOnly = false)),
            ],
          ),
          const SizedBox(height: 16),
          if (list.isEmpty)
            const StateBox(
              icon: Icons.verified_user_outlined,
              title: 'Tidak Ada Laporan',
              message: 'Semua laporan sudah ditindaklanjuti.',
            )
          else
            for (final r in list)
              ReportTile(
                report: r,
                showReporter: true,
                trailing: r.status.isOpen
                    ? Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (r.status == ReportStatus.submitted)
                            ShButton(
                              label: 'Tinjau',
                              variant: ShButtonVariant.secondary,
                              small: true,
                              onPressed: () => _act(r, ReportStatus.reviewing),
                            ),
                          ShButton(label: 'Selesai Ditindak', small: true, onPressed: () => _act(r, ReportStatus.resolved)),
                          ShButton(
                            label: 'Tidak Terbukti',
                            variant: ShButtonVariant.ghost,
                            small: true,
                            onPressed: () => _act(r, ReportStatus.rejected),
                          ),
                        ],
                      )
                    : null,
              ),
        ],
      ),
    );
  }
}
