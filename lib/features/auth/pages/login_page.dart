import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/models/models.dart';
import '../state/auth_controller.dart';

/// AUTH-03 — Login (gaya hijau tua): email + kata sandi → Supabase Auth.
/// Kode OTP hanya dipakai saat mendaftar (email baru). Tombol "Masuk Cepat Demo"
/// → sesi demo lokal per peran.
class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final role = await ref
          .read(authControllerProvider.notifier)
          .login(_email.text.trim(), _password.text);
      if (!mounted) return;
      showShToast(context, 'Berhasil masuk ke Shareasa!', ToastType.success);
      context.go(role.homeRoute);
    } on AuthFailure catch (e) {
      if (mounted) showShToast(context, e.message, ToastType.error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _demo(AppRole role) {
    ref.read(authControllerProvider.notifier).loginDemo(role);
    final label = switch (role) {
      AppRole.umkm => 'UMKM',
      AppRole.beneficiary => 'Penerima',
      AppRole.donor => 'Donatur',
      AppRole.admin => 'Admin',
    };
    showShToast(context, 'Masuk sebagai demo $label', ToastType.success);
    context.go(role.homeRoute);
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.forest900,
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment(-0.3, -1),
              end: Alignment(0.3, 1),
              colors: [AppColors.forest950, AppColors.forest900, AppColors.forest800],
              stops: [0, 0.65, 1],
            ),
          ),
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 26, 24, 32),
              child: AutofillGroup(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(child: AppLogoBox()),
                      const SizedBox(height: 12),
                      Text('Selamat Datang', textAlign: TextAlign.center, style: AppText.display.white),
                      const SizedBox(height: 6),
                      Text(
                        'Masuk ke akun Shareasa Anda untuk mulai berbagi.',
                        textAlign: TextAlign.center,
                        style: AppText.bodySm.copyWith(color: const Color(0xBFFFFFFF)),
                      ),
                      const SizedBox(height: 20),
                      ShTextField(
                        label: 'Email',
                        controller: _email,
                        hint: 'nama@email.com',
                        required: true,
                        dark: true,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        textInputAction: TextInputAction.next,
                        validator: Validators.all([Validators.required(), Validators.email()]),
                      ),
                      const SizedBox(height: 12),
                      ShTextField(
                        label: 'Kata Sandi',
                        controller: _password,
                        hint: 'Minimal 6 karakter',
                        required: true,
                        dark: true,
                        obscure: true,
                        autofillHints: const [AutofillHints.password],
                        textInputAction: TextInputAction.done,
                        validator: Validators.all([
                          Validators.required(),
                          Validators.minLength(6, 'Kata sandi minimal 6 karakter.'),
                        ]),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: ShTextLink(
                            'Lupa kata sandi?',
                            color: AppColors.orange500,
                            style: AppText.caption,
                            onTap: () => context.push('/forgot-password'),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      ShButton(
                        label: 'Masuk',
                        variant: ShButtonVariant.accent,
                        block: true,
                        loading: _loading,
                        onPressed: _submit,
                      ),
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0x14FFFFFF),
                          border: Border.all(color: const Color(0x24FFFFFF)),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Masuk Cepat Demo (Pilih Peran)', style: AppText.caption.w700.white),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                for (final r in AppRole.publicRoles) ...[
                                  Expanded(
                                    child: ShButton(
                                      label: switch (r) {
                                        AppRole.donor => 'Donatur',
                                        AppRole.umkm => 'UMKM',
                                        AppRole.beneficiary => 'Penerima',
                                        AppRole.admin => 'Admin',
                                      },
                                      variant: ShButtonVariant.glass,
                                      small: true,
                                      block: true,
                                      onPressed: () => _demo(r),
                                    ),
                                  ),
                                  if (r != AppRole.publicRoles.last) const SizedBox(width: 8),
                                ],
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Mode demo memakai data contoh dan tidak tersimpan ke server.',
                              style: AppText.micro.copyWith(color: const Color(0x99FFFFFF), fontWeight: FontWeight.w400),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text('Belum punya akun? ', style: AppText.bodySm.copyWith(color: const Color(0xCCFFFFFF))),
                          ShTextLink(
                            'Daftar Sekarang',
                            color: AppColors.orange500,
                            underline: true,
                            onTap: () => context.push('/register'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Center(
                        child: ShButton(
                          label: 'Portal Khusus Administrator →',
                          icon: Icons.admin_panel_settings_outlined,
                          variant: ShButtonVariant.glass,
                          small: true,
                          onPressed: () => context.push('/admin/login'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
