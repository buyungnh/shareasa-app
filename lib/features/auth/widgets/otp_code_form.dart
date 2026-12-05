import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/widgets/widgets.dart';

/// Langkah isi kode OTP email: input angka, hitung mundur kirim ulang, dan tombol kembali.
/// Dipakai halaman Masuk dengan OTP dan form Daftar. Galat ditampilkan oleh pemanggil.
class OtpCodeForm extends StatefulWidget {
  const OtpCodeForm({
    super.key,
    required this.email,
    required this.onVerify,
    required this.onResend,
    required this.onBack,
    this.backLabel = 'Ganti Email',
    this.notice,
  });

  final String email;
  final Future<void> Function(String code) onVerify;

  /// Mengembalikan `true` bila kode baru terkirim (hitung mundur dimulai ulang).
  final Future<bool> Function() onResend;
  final VoidCallback onBack;
  final String backLabel;

  /// Keterangan tambahan di bawah info pengiriman (mis. email sudah terdaftar).
  final String? notice;

  /// Jeda minimal Supabase antar-permintaan kode untuk email yang sama.
  static const resendDelay = 60;

  @override
  State<OtpCodeForm> createState() => _OtpCodeFormState();
}

class _OtpCodeFormState extends State<OtpCodeForm> {
  final _formKey = GlobalKey<FormState>();
  final _code = TextEditingController();
  bool _loading = false;
  int _cooldown = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startCooldown(); // widget ini muncul tepat setelah kode terkirim
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    _cooldown = OtpCodeForm.resendDelay;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _cooldown--);
      if (_cooldown <= 0) t.cancel();
    });
  }

  Future<void> _verify() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      await widget.onVerify(_code.text);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resend() async {
    setState(() => _loading = true);
    try {
      if (await widget.onResend() && mounted) {
        _code.clear();
        setState(_startCooldown);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ShCard(
            soft: true,
            child: Row(
              children: [
                const IconBox(icon: Icons.mark_email_read_outlined),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Kode OTP telah dikirim ke ${widget.email}. Periksa kotak masuk atau folder spam, '
                    'lalu masukkan kodenya di bawah.',
                    style: AppText.bodySm.secondary,
                  ),
                ),
              ],
            ),
          ),
          if (widget.notice case final notice?) ...[
            const SizedBox(height: 10),
            ShCard(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline_rounded, size: 18, color: AppColors.warning),
                  const SizedBox(width: 10),
                  Expanded(child: Text(notice, style: AppText.caption)),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          ShTextField(
            label: 'Kode OTP',
            controller: _code,
            hint: 'Contoh: 123456',
            required: true,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            textInputAction: TextInputAction.done,
            // Angka saja (spasi dari salinan email dibuang). Panjang kode diatur di
            // Supabase (bawaan 6 digit), jadi 6–10 digit diterima.
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ],
            validator: (v) => RegExp(r'^\d{6,10}$').hasMatch(v ?? '')
                ? null
                : 'Masukkan kode OTP dari email (minimal 6 angka).',
          ),
          const SizedBox(height: 20),
          ShButton(label: 'Verifikasi & Masuk', block: true, loading: _loading, onPressed: _verify),
          const SizedBox(height: 16),
          Center(
            child: _cooldown > 0
                ? Text('Kirim ulang kode dalam $_cooldown detik', style: AppText.caption.muted)
                : ShTextLink('Kirim Ulang Kode', onTap: _loading ? () {} : _resend),
          ),
          const SizedBox(height: 10),
          Center(child: ShTextLink(widget.backLabel, onTap: widget.onBack)),
        ],
      ),
    );
  }
}
