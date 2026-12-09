import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/services/providers.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/state/app_store.dart';
import '../../auth/state/auth_controller.dart';

/// ADMIN-LOGIN — Gerbang masuk terpisah khusus Administrator Shareasa.
class AdminLoginPage extends ConsumerStatefulWidget {
  const AdminLoginPage({super.key});

  @override
  ConsumerState<AdminLoginPage> createState() => _AdminLoginPageState();
}

class _AdminLoginPageState extends ConsumerState<AdminLoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).loginAdmin(_email.text, _password.text);
      if (!mounted) return;
      showShToast(context, 'Selamat datang di Panel Admin Shareasa!', ToastType.success);
      context.go('/admin/dashboard');
    } on AuthFailure catch (e) {
      if (mounted) {
        setState(() => _error = e.message);
        showShToast(context, e.message, ToastType.error);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _demoAdmin() async {
    final service = ref.read(authServiceProvider);
    if (service.currentSession != null) {
      await service.signOut();
    }
    if (!mounted) return;
    ref.read(authControllerProvider.notifier).loginDemoAdmin();
    showShToast(context, 'Masuk sebagai Demo Admin (Offline)', ToastType.success);
    context.go('/admin/dashboard');
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final activeName = ref.watch(appStoreProvider.select((s) => s.profileOf(auth.role).name));
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xFF0F172A),
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment(-0.3, -1),
              end: Alignment(0.3, 1),
              colors: [Color(0xFF0B1120), Color(0xFF112A22), AppColors.forest900],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 32),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 68,
                            height: 68,
                            decoration: BoxDecoration(
                              color: const Color(0x24F59E0B),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: const Color(0x66F59E0B)),
                            ),
                            child: const Icon(Icons.admin_panel_settings_rounded, size: 36, color: AppColors.orange500),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text('Portal Admin Shareasa', textAlign: TextAlign.center, style: AppText.display.white),
                        const SizedBox(height: 6),
                        Text(
                          'Panel manajemen produk, stok, logistik, promo, dan analitik. Terpisah dari akses pengguna biasa.',
                          textAlign: TextAlign.center,
                          style: AppText.caption.copyWith(color: const Color(0xCCFFFFFF)),
                        ),
                        const SizedBox(height: 16),
                        if (auth.isLoggedIn && !auth.role.isAdmin) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0x28F59E0B),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: const Color(0x66F59E0B)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.swap_horiz_rounded, size: 18, color: AppColors.orange500),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Anda sedang login sebagai $activeName (${auth.role.label}). Masuk di sini untuk beralih ke sesi Administrator.',
                                    style: AppText.micro.copyWith(color: const Color(0xFFFDF3C7)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0x18FFFFFF),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0x28FFFFFF)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.verified_user_outlined, size: 18, color: AppColors.orange500),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Dilindungi Supabase RLS & verifikasi peran Administrator.',
                                  style: AppText.micro.copyWith(color: const Color(0xE6FFFFFF)),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        ShTextField(
                          label: 'Email Administrator',
                          controller: _email,
                          hint: 'admin@shareasa.id',
                          required: true,
                          dark: true,
                          keyboardType: TextInputType.emailAddress,
                          validator: Validators.all([Validators.required(), Validators.email()]),
                        ),
                        const SizedBox(height: 12),
                        ShTextField(
                          label: 'Kata Sandi Admin',
                          controller: _password,
                          hint: 'Masukkan kata sandi admin',
                          required: true,
                          dark: true,
                          obscure: true,
                          validator: Validators.all([
                            Validators.required(),
                            Validators.minLength(6, 'Kata sandi minimal 6 karakter.'),
                          ]),
                        ),
                        const SizedBox(height: 18),
                        if (_error != null) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0x28EF4444),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: const Color(0x88EF4444)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.error_outline_rounded, size: 18, color: Color(0xFFFCA5A5)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _error!,
                                    style: AppText.micro.copyWith(color: const Color(0xFFFEE2E2)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                        ShButton(
                          label: 'Masuk ke Panel Admin',
                          variant: ShButtonVariant.accent,
                          block: true,
                          loading: _loading,
                          onPressed: _submit,
                        ),
                        const SizedBox(height: 14),
                        ShButton(
                          label: 'Masuk Demo Admin (Offline)',
                          icon: Icons.preview_outlined,
                          variant: ShButtonVariant.glass,
                          small: true,
                          block: true,
                          onPressed: _demoAdmin,
                        ),
                        const SizedBox(height: 20),
                        Center(
                          child: ShTextLink(
                            auth.isLoggedIn && !auth.role.isAdmin
                                ? '← Kembali ke Beranda ${auth.role.label}'
                                : '← Kembali ke Login Pengguna Biasa',
                            color: const Color(0xBFFFFFFF),
                            style: AppText.caption,
                            onTap: () => context.go(
                              auth.isLoggedIn && !auth.role.isAdmin ? auth.role.homeRoute : '/login',
                            ),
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
      ),
    );
  }
}
