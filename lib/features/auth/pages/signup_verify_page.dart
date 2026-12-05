import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/widgets.dart';
import '../state/auth_controller.dart';
import '../widgets/otp_code_form.dart';
import 'register_page.dart';

/// AUTH-04b — Daftar (langkah 2 dari 2): masukkan kode OTP yang dikirim ke email baru.
/// Setelah kode cocok, kata sandi & profil disimpan lalu pengguna masuk ke beranda perannya.
class SignupVerifyPage extends ConsumerStatefulWidget {
  const SignupVerifyPage({super.key});

  /// Hasil `pop` ke form Daftar bila email ternyata sudah dipakai akun lain.
  static const emailTaken = 'taken';

  @override
  ConsumerState<SignupVerifyPage> createState() => _SignupVerifyPageState();
}

class _SignupVerifyPageState extends ConsumerState<SignupVerifyPage> {
  // Dibaca sekali: setelah kode cocok, isian di state dihapus (termasuk kata sandi).
  late final SignupForm? form = ref.read(authControllerProvider).pendingSignup;

  @override
  Widget build(BuildContext context) {
    final form = this.form;
    final auth = ref.read(authControllerProvider.notifier);

    Future<void> verify(String code) async {
      try {
        final res = await auth.verifySignupOtp(code);
        if (!context.mounted) return;
        final f = form!;
        if (res.role != f.role) {
          showShToast(
            context,
            'Akun ini tercatat sebagai ${res.role.label} dari pendaftaran sebelumnya.',
            ToastType.warning,
          );
        } else if (!res.profileSaved) {
          showShToast(
            context,
            'Pendaftaran berhasil, tapi alamat belum tersimpan ke server. Lengkapi lagi di menu Profil.',
            ToastType.warning,
          );
        } else {
          showShToast(context, 'Pendaftaran berhasil. Selamat datang, ${f.name}!', ToastType.success);
        }
        context.go(res.role.homeRoute);
      } on EmailAlreadyRegistered {
        if (context.mounted) context.pop(SignupVerifyPage.emailTaken);
      } on AuthFailure catch (e) {
        if (context.mounted) showShToast(context, e.message, ToastType.error);
      }
    }

    Future<bool> resend() async {
      try {
        await auth.resendSignupOtp();
        if (context.mounted) showShToast(context, 'Kode OTP baru telah dikirim.', ToastType.success);
        return true;
      } on AuthFailure catch (e) {
        if (context.mounted) showShToast(context, e.message, ToastType.error);
        return false;
      }
    }

    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Verifikasi Email'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        child: form == null
            ? StateBox(
                icon: Icons.error_outline_rounded,
                variant: StateVariant.error,
                title: 'Data Pendaftaran Tidak Ditemukan',
                message: 'Silakan isi form Daftar lagi untuk menerima kode OTP baru.',
                actionLabel: 'Isi Form Daftar',
                onAction: () => context.go('/register'),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SignupSteps(current: 2),
                  const SizedBox(height: 16),
                  OtpCodeForm(
                    email: form.email,
                    onVerify: verify,
                    onResend: resend,
                    onBack: () => context.canPop() ? context.pop() : context.go('/register'),
                    backLabel: 'Ubah Data Pendaftaran',
                  ),
                ],
              ),
      ),
    );
  }
}
