import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';
import '../state/auth_controller.dart';
import '../widgets/otp_code_form.dart';

/// AUTH-05 — Lupa Kata Sandi dengan kode angka (tanpa tautan):
/// 1) isi email → kode pemulihan dikirim (`resetPasswordForEmail`, template "Reset Password");
/// 2) isi kode + kata sandi baru → `verifyOTP(type: recovery)` → `updateUser(password)`;
/// lalu masuk lagi dengan kata sandi baru.
class ForgotPasswordPage extends ConsumerStatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  ConsumerState<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends ConsumerState<ForgotPasswordPage> {
  final _emailForm = GlobalKey<FormState>();
  final _resetForm = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _loading = false;
  String? _sentTo;
  int _cooldown = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in [_email, _code, _password, _confirm]) {
      c.dispose();
    }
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

  Future<void> _send({bool resend = false}) async {
    if (!resend && !_emailForm.currentState!.validate()) return;
    final email = resend ? _sentTo! : _email.text.trim();
    setState(() => _loading = true);
    try {
      await ref.read(authControllerProvider.notifier).resetPassword(email);
      if (!mounted) return;
      setState(() {
        _sentTo = email;
        _code.clear();
        _startCooldown();
      });
      showShToast(context, resend ? 'Kode baru telah dikirim.' : 'Kode pemulihan telah dikirim.', ToastType.success);
    } on AuthFailure catch (e) {
      if (mounted) showShToast(context, e.message, ToastType.error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    if (!_resetForm.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      await ref.read(authControllerProvider.notifier).confirmPasswordReset(_sentTo!, _code.text, _password.text);
      if (!mounted) return;
      showShToast(context, 'Kata sandi berhasil diubah. Silakan masuk dengan kata sandi baru.', ToastType.success);
      context.go('/login');
    } on AuthFailure catch (e) {
      if (mounted) showShToast(context, e.message, ToastType.error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sentTo = _sentTo;
    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Lupa Kata Sandi'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: sentTo == null ? _emailStep() : _resetStep(sentTo),
      ),
    );
  }

  Widget _info(IconData icon, String text) => ShCard(
        soft: true,
        child: Row(
          children: [
            IconBox(icon: icon),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: AppText.bodySm.secondary)),
          ],
        ),
      );

  Widget _emailStep() => Form(
        key: _emailForm,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _info(
              Icons.shield_outlined,
              'Masukkan email akun Shareasa Anda. Kami akan mengirim kode angka untuk membuat kata sandi baru.',
            ),
            const SizedBox(height: 16),
            ShTextField(
              label: 'Email Terdaftar',
              controller: _email,
              hint: 'nama@email.com',
              required: true,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              validator: Validators.all([Validators.required(), Validators.email()]),
            ),
            const SizedBox(height: 20),
            ShButton(label: 'Kirim Kode Pemulihan', block: true, loading: _loading, onPressed: _send),
          ],
        ),
      );

  Widget _resetStep(String email) => Form(
        key: _resetForm,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _info(
              Icons.mark_email_read_outlined,
              'Jika $email terdaftar, kode pemulihan sudah dikirim ke sana. Periksa kotak masuk atau folder '
              'spam, lalu isi kode dan kata sandi baru di bawah.',
            ),
            const SizedBox(height: 16),
            ShTextField(
              label: 'Kode Pemulihan',
              controller: _code,
              hint: 'Contoh: 123456',
              required: true,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              textInputAction: TextInputAction.next,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
              validator: (v) => RegExp(r'^\d{6,10}$').hasMatch(v ?? '')
                  ? null
                  : 'Masukkan kode dari email (minimal 6 angka).',
            ),
            const SizedBox(height: 12),
            ShTextField(
              label: 'Kata Sandi Baru',
              controller: _password,
              hint: 'Minimal 6 karakter',
              required: true,
              obscure: true,
              autofillHints: const [AutofillHints.newPassword],
              textInputAction: TextInputAction.next,
              validator: Validators.all([
                Validators.required(),
                Validators.minLength(6, 'Kata sandi minimal 6 karakter.'),
              ]),
            ),
            const SizedBox(height: 12),
            ShTextField(
              label: 'Konfirmasi Kata Sandi Baru',
              controller: _confirm,
              hint: 'Ulangi kata sandi baru',
              required: true,
              obscure: true,
              textInputAction: TextInputAction.done,
              validator: Validators.all([Validators.required(), Validators.matches(() => _password.text)]),
            ),
            const SizedBox(height: 20),
            ShButton(label: 'Simpan Kata Sandi Baru', block: true, loading: _loading, onPressed: _save),
            const SizedBox(height: 16),
            Center(
              child: _cooldown > 0
                  ? Text('Kirim ulang kode dalam $_cooldown detik', style: AppText.caption.muted)
                  : ShTextLink('Kirim Ulang Kode', onTap: _loading ? () {} : () => _send(resend: true)),
            ),
            const SizedBox(height: 10),
            Center(
              child: ShTextLink('Ganti Email', onTap: () {
                _timer?.cancel();
                setState(() {
                  _sentTo = null;
                  _cooldown = 0;
                });
              }),
            ),
          ],
        ),
      );
}
