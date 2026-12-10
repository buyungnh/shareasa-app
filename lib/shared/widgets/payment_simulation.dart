import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/utils/formatters.dart';
import '../../core/widgets/widgets.dart';

/// Kartu pembayaran QRIS resmi Shareasa untuk Donasi & Fidyah:
/// menampilkan kode QR resmi Shareasa + nominal + hitung mundur,
/// dilanjutkan unggah screenshot bukti bayar untuk verifikasi Admin.
class PaymentSimulationCard extends StatefulWidget {
  const PaymentSimulationCard({
    super.key,
    this.method = 'QRIS',
    required this.amount,
    this.recipientLabel = 'Shareasa',
  });

  final String method;
  final int amount;
  final String recipientLabel;

  @override
  State<PaymentSimulationCard> createState() => _PaymentSimulationCardState();
}

class _PaymentSimulationCardState extends State<PaymentSimulationCard> {
  static const _initialSeconds = 15 * 60;
  int _remaining = _initialSeconds;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_remaining > 0) {
        setState(() => _remaining--);
      } else {
        _timer?.cancel();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String get _gatewayRef => 'QRIS-${widget.amount % 9999 + 1000}';

  String get _countdown {
    final m = (_remaining ~/ 60).toString().padLeft(2, '0');
    final s = (_remaining % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _copy(String value, String label) {
    Clipboard.setData(ClipboardData(text: value));
    showShToast(context, '$label disalin.', ToastType.success);
  }

  @override
  Widget build(BuildContext context) {
    return ShCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const IconBox(
                icon: Icons.qr_code_2_rounded,
                bg: AppColors.sage100,
                fg: AppColors.forest700,
                size: 38,
                iconSize: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pembayaran QRIS',
                      style: AppText.cardTitle,
                    ),
                    Text(
                      '${widget.recipientLabel} · Ref $_gatewayRef',
                      style: AppText.caption,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              StatusBadge(
                _remaining > 0 ? _countdown : 'Kedaluwarsa',
                icon: Icons.timer_outlined,
                tone: _remaining > 60 ? BadgeTone.warning : BadgeTone.error,
              ),
            ],
          ),
          const Divider(height: 22),

          // Nominal & tombol salin
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.cream50,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('TOTAL PEMBAYARAN', style: AppText.micro.muted),
                      const SizedBox(height: 2),
                      Text(formatRupiah(widget.amount), style: AppText.title.forest.num),
                    ],
                  ),
                ),
                ShButton(
                  label: 'Salin',
                  icon: Icons.copy_rounded,
                  variant: ShButtonVariant.secondary,
                  small: true,
                  onPressed: () => _copy('${widget.amount}', 'Nominal'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          Center(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: AppColors.border, width: 1.5),
                boxShadow: AppShadows.xs,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      StatusBadge('QRIS RESMI', tone: BadgeTone.forest),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    child: Image.asset(
                      'assets/images/qris_shareasa.png',
                      width: 220,
                      height: 220,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Dapat dipindai dari semua e-wallet & mobile banking berlogo QRIS',
                    style: AppText.micro.muted,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          const _PaymentSteps(
            steps: [
              'Buka aplikasi e-wallet atau mobile banking yang mendukung QRIS.',
              'Scan kode QRIS di atas lalu transfer sesuai nominal total pembayaran.',
              'Screenshot bukti transfer Anda, lalu unggah di kolom bawah untuk diverifikasi Admin.',
            ],
          ),

          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.infoBg,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline_rounded, size: 16, color: AppColors.info),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Setelah transfer via QRIS, unggah screenshot bukti pembayaran di bawah. Admin Shareasa akan memverifikasi pembayaran Anda hingga berstatus Lunas.',
                    style: AppText.micro.copyWith(color: AppColors.info, fontWeight: FontWeight.w600),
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

class _PaymentSteps extends StatelessWidget {
  const _PaymentSteps({required this.steps});
  final List<String> steps;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Cara Pembayaran QRIS', style: AppText.caption.w700.withColor(AppColors.textPrimary)),
        const SizedBox(height: 6),
        for (var i = 0; i < steps.length; i++) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${i + 1}. ', style: AppText.micro.w700.forest),
                Expanded(child: Text(steps[i], style: AppText.micro.secondary)),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
