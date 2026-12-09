import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/utils/formatters.dart';
import '../../core/widgets/widgets.dart';

/// Kartu simulasi pembayaran interaktif untuk Donasi & Fidyah:
/// - **QRIS**: menampilkan kode QR resmi yang diunggah pengguna + nominal + hitung mundur.
/// - **Virtual Account / E-Wallet**: menampilkan nomor VA / akun simulasi + tombol salin.
///
/// Sepenuhnya simulasi — tidak ada transaksi uang sungguhan atau koneksi payment gateway.
class PaymentSimulationCard extends StatefulWidget {
  const PaymentSimulationCard({
    super.key,
    required this.method,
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

  bool get _isQris => widget.method.toLowerCase().contains('qris');
  bool get _isCod => widget.method.toLowerCase().contains('cod');
  bool get _isEwallet {
    final l = widget.method.toLowerCase();
    return l.contains('gopay') || l.contains('ovo') || l.contains('dana') || l.contains('shopeepay');
  }

  String get _gatewayRef {
    final code = widget.method.replaceAll(RegExp(r'[^A-Za-z]'), '').toUpperCase();
    final prefix = code.length >= 3 ? code.substring(0, 3) : 'SBX';
    return 'SBX-$prefix-${widget.amount % 9999 + 1000}';
  }

  String get _countdown {
    final m = (_remaining ~/ 60).toString().padLeft(2, '0');
    final s = (_remaining % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String get _simAccountNumber {
    final lower = widget.method.toLowerCase();
    if (lower.contains('bca')) return '3901 0812 3456 7890';
    if (lower.contains('mandiri')) return '8890 8081 2345 6789';
    if (lower.contains('gopay') || lower.contains('ovo') || lower.contains('dana')) return '0812-3456-7890';
    return '7001 0812 3456 7890';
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
              IconBox(
                icon: _isQris ? Icons.qr_code_2_rounded : Icons.account_balance_wallet_outlined,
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
                      _isQris
                          ? 'Pembayaran QRIS (Gateway Sandbox)'
                          : _isCod
                              ? 'COD · Bayar di Tempat'
                              : _isEwallet
                                  ? '${widget.method} (E-Wallet Sandbox)'
                                  : '${widget.method} (Gateway Sandbox)',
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

          if (_isCod) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.sage50,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.sage400),
              ),
              child: Row(
                children: [
                  const IconBox(
                    icon: Icons.payments_outlined,
                    bg: AppColors.forest700,
                    fg: AppColors.white,
                    size: 40,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('CASH ON DELIVERY (COD)', style: AppText.micro.forest),
                        const SizedBox(height: 2),
                        Text(
                          'Siapkan uang tunai ${formatRupiah(widget.amount)} saat paket dijemput/serah terima dengan kurir atau mitra UMKM.',
                          style: AppText.caption,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const _PaymentSteps(
              steps: [
                'Tidak ada pembayaran di muka (saldo tidak terpotong).',
                'Pesanan langsung diteruskan ke dapur UMKM untuk disiapkan.',
                'Bayar tunai langsung ke kurir/relawan saat serah terima paket.',
              ],
            ),
          ] else if (_isQris) ...[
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
                        StatusBadge('QRIS · SIMULASI', tone: BadgeTone.forest),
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
                      'Didukung GoPay, OVO, DANA, ShopeePay, BCA, Mandiri & bank lainnya',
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
                'Arahkan kamera ke kode QR di atas (hanya untuk pratinjau simulasi).',
                'Tekan tombol konfirmasi di bawah untuk mensimulasikan pembayaran selesai.',
              ],
            ),
          ] else ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.sage50,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.sage400),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('NOMOR ${widget.method.toUpperCase()} (SIMULASI)', style: AppText.micro.forest),
                        const SizedBox(height: 4),
                        Text(_simAccountNumber, style: AppText.section.forest.num),
                      ],
                    ),
                  ),
                  ShButton(
                    label: 'Salin',
                    icon: Icons.copy_rounded,
                    variant: ShButtonVariant.secondary,
                    small: true,
                    onPressed: () => _copy(_simAccountNumber.replaceAll(' ', ''), 'Nomor pembayaran'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _PaymentSteps(
              steps: [
                'Salin nomor ${widget.method} simulasi di atas.',
                'Cocokkan nominal ${formatRupiah(widget.amount)} (tidak perlu transfer nyata).',
                'Tekan tombol konfirmasi di bawah untuk menyelesaikan simulasi pembayaran.',
              ],
            ),
          ],

          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.warningBg,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline_rounded, size: 16, color: AppColors.warning),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Simulasi pembayaran — jangan mentransfer dana sungguhan. Konfirmasi hanya mencatat transaksi di aplikasi.',
                    style: AppText.micro.copyWith(color: AppColors.warning, fontWeight: FontWeight.w600),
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
        Text('Cara Pembayaran (Simulasi)', style: AppText.caption.w700.withColor(AppColors.textPrimary)),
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
