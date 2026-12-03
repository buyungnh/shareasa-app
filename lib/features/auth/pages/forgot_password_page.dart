import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';
import '../state/auth_controller.dart';

/// AUTH-05 — Lupa Kata Sandi (Supabase `resetPasswordForEmail`).
class ForgotPasswordPage extends ConsumerStatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  ConsumerState<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends ConsumerState<ForgotPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _loading = false;
  String? _sentTo;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      await ref.read(authControllerProvider.notifier).resetPassword(_email.text.trim());
      if (mounted) setState(() => _sentTo = _email.text.trim());
    } on AuthFailure catch (e) {
      if (mounted) showShToast(context, e.message, ToastType.error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Lupa Kata Sandi'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: _sentTo != null
            ? StateBox(
                icon: Icons.check_circle_outline_rounded,
                variant: StateVariant.success,
                title: 'Tautan Reset Terkirim',
                message: 'Instruksi pengaturan ulang kata sandi telah dikirim ke $_sentTo. Periksa kotak masuk atau folder spam Anda.',
                actionLabel: 'Kembali ke Halaman Masuk',
                onAction: () => context.go('/login'),
              )
            : Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ShCard(
                      soft: true,
                      child: Row(
                        children: [
                          const IconBox(icon: Icons.shield_outlined),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Masukkan email terdaftar Anda. Kami akan mengirimkan tautan untuk mengatur ulang kata sandi.',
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
                      validator: Validators.all([Validators.required(), Validators.email()]),
                    ),
                    const SizedBox(height: 20),
                    ShButton(label: 'Kirim Tautan Reset', block: true, loading: _loading, onPressed: _submit),
                  ],
                ),
              ),
      ),
    );
  }
}
