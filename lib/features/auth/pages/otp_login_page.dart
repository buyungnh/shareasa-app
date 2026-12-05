import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';
import '../state/auth_controller.dart';

/// AUTH-03b — Masuk tanpa kata sandi: kode OTP dikirim ke email terdaftar
/// (Supabase `signInWithOtp` → `verifyOTP`).
class OtpLoginPage extends ConsumerStatefulWidget {
  const OtpLoginPage({super.key, this.initialEmail = ''});

  final String initialEmail;

  /// Jeda minimal Supabase antar-permintaan kode untuk email yang sama.
  static const resendDelay = 60;

  @override
  ConsumerState<OtpLoginPage> createState() => _OtpLoginPageState();
}

class _OtpLoginPageState extends ConsumerState<OtpLoginPage> {
  final _emailForm = GlobalKey<FormState>();
  final _codeForm = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.initialEmail);
  final _code = TextEditingController();
  bool _loading = false;
  String? _sentTo;
  int _cooldown = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _cooldown = OtpLoginPage.resendDelay);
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
      await ref.read(authControllerProvider.notifier).sendLoginOtp(email);
      if (!mounted) return;
      setState(() => _sentTo = email);
      _code.clear();
      _startCooldown();
      showShToast(context, resend ? 'Kode OTP baru telah dikirim.' : 'Kode OTP telah dikirim ke email Anda.',
          ToastType.success);
    } on AuthFailure catch (e) {
      if (mounted) showShToast(context, e.message, ToastType.error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _verify() async {
    if (!_codeForm.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final role = await ref.read(authControllerProvider.notifier).verifyLoginOtp(_sentTo!, _code.text);
      if (!mounted) return;
      showShToast(context, 'Berhasil masuk ke Shareasa!', ToastType.success);
      context.go(role.homeRoute);
    } on AuthFailure catch (e) {
      if (mounted) showShToast(context, e.message, ToastType.error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _changeEmail() {
    _timer?.cancel();
    setState(() {
      _sentTo = null;
      _cooldown = 0;
      _code.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Masuk dengan Kode OTP'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: _sentTo == null ? _emailStep() : _codeStep(_sentTo!),
      ),
    );
  }

  Widget _intro(IconData icon, String text) => ShCard(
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
            _intro(
              Icons.mark_email_unread_outlined,
              'Masukkan email akun Shareasa Anda. Kami akan mengirim kode OTP sekali pakai '
              'untuk masuk tanpa kata sandi.',
            ),
            const SizedBox(height: 16),
            ShTextField(
              label: 'Email Terdaftar',
              controller: _email,
              hint: 'nama@email.com',
              required: true,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              textInputAction: TextInputAction.done,
              validator: Validators.all([Validators.required(), Validators.email()]),
            ),
            const SizedBox(height: 20),
            ShButton(label: 'Kirim Kode OTP', block: true, loading: _loading, onPressed: _send),
            const SizedBox(height: 20),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('Belum punya akun? ', style: AppText.bodySm.secondary),
                ShTextLink('Daftar Sekarang', underline: true, onTap: () => context.push('/register')),
              ],
            ),
          ],
        ),
      );

  Widget _codeStep(String email) => Form(
        key: _codeForm,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _intro(
              Icons.mark_email_read_outlined,
              'Kode OTP telah dikirim ke $email. Periksa kotak masuk atau folder spam, '
              'lalu masukkan kodenya di bawah.',
            ),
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
                  : ShTextLink('Kirim Ulang Kode', onTap: _loading ? () {} : () => _send(resend: true)),
            ),
            const SizedBox(height: 10),
            Center(child: ShTextLink('Ganti Email', onTap: _changeEmail)),
          ],
        ),
      );
}
