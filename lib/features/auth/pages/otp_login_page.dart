import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';
import '../state/auth_controller.dart';
import '../widgets/otp_code_form.dart';

/// AUTH-03b — Masuk tanpa kata sandi untuk akun yang sudah terdaftar: kode OTP dikirim
/// ke email (Supabase `signInWithOtp` → `verifyOTP`). Akun baru lewat form Daftar.
class OtpLoginPage extends ConsumerStatefulWidget {
  const OtpLoginPage({super.key, this.initialEmail = ''});

  final String initialEmail;

  @override
  ConsumerState<OtpLoginPage> createState() => _OtpLoginPageState();
}

class _OtpLoginPageState extends ConsumerState<OtpLoginPage> {
  final _formKey = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.initialEmail);
  bool _loading = false;
  String? _sentTo;
  int _sends = 0;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<bool> _send(String email, {bool resend = false}) async {
    try {
      await ref.read(authControllerProvider.notifier).sendLoginOtp(email);
      if (mounted) {
        showShToast(context, resend ? 'Kode OTP baru telah dikirim.' : 'Kode OTP telah dikirim ke email Anda.',
            ToastType.success);
      }
      return true;
    } on AuthFailure catch (e) {
      if (mounted) showShToast(context, e.message, ToastType.error);
      return false;
    }
  }

  Future<void> _submitEmail() async {
    if (!_formKey.currentState!.validate()) return;
    final email = _email.text.trim();
    setState(() => _loading = true);
    final sent = await _send(email);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (sent) {
        _sentTo = email;
        _sends++;
      }
    });
  }

  Future<void> _verify(String code) async {
    try {
      final role = await ref.read(authControllerProvider.notifier).verifyLoginOtp(_sentTo!, code);
      if (!mounted) return;
      showShToast(context, 'Berhasil masuk ke Shareasa!', ToastType.success);
      context.go(role.homeRoute);
    } on AuthFailure catch (e) {
      if (mounted) showShToast(context, e.message, ToastType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sentTo = _sentTo;
    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Masuk dengan Kode OTP'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: sentTo == null
            ? _emailStep()
            : OtpCodeForm(
                key: ValueKey(_sends),
                email: sentTo,
                onVerify: _verify,
                onResend: () => _send(sentTo, resend: true),
                onBack: () => setState(() => _sentTo = null),
              ),
      ),
    );
  }

  Widget _emailStep() => Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ShCard(
              soft: true,
              child: Row(
                children: [
                  const IconBox(icon: Icons.mark_email_unread_outlined),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Masukkan email akun Shareasa Anda. Kami akan mengirim kode OTP sekali pakai '
                      'untuk masuk tanpa kata sandi.',
                      style: AppText.bodySm.secondary,
                    ),
                  ),
                ],
              ),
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
            ShButton(label: 'Kirim Kode OTP', block: true, loading: _loading, onPressed: _submitEmail),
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
}
