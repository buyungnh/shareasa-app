import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/sync_service.dart';
import '../state/app_store.dart';

/// Pencairan otomatis harian untuk mode demo/lokal (tanpa Supabase): dicek tiap menit,
/// berjalan sekali sehari saat jam cair tiba. Untuk akun asli, pencairan dijalankan
/// server oleh pg_cron (`jalankan_pencairan_harian`).
///
/// Timer dipegang widget (bukan provider) agar ikut berhenti saat aplikasi ditutup.
class PayoutAutoRunner extends ConsumerStatefulWidget {
  const PayoutAutoRunner({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<PayoutAutoRunner> createState() => _PayoutAutoRunnerState();
}

class _PayoutAutoRunnerState extends ConsumerState<PayoutAutoRunner> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted || ref.read(syncEnabledProvider)) return;
      ref.read(appStoreProvider.notifier).autoPayoutTick(DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
