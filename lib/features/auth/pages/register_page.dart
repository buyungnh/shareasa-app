import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';
import '../state/auth_controller.dart';

/// AUTH-04 — Daftar Akun Baru → lanjut Pilih Peran.
class RegisterPage extends ConsumerStatefulWidget {
  const RegisterPage({super.key});

  @override
  ConsumerState<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends ConsumerState<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _agree = false;
  String? _agreeError;

  @override
  void initState() {
    super.initState();
    final pending = ref.read(authControllerProvider).pendingUser;
    if (pending != null) {
      _name.text = pending.name;
      _email.text = pending.email;
      _phone.text = pending.phone;
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    final valid = _formKey.currentState!.validate();
    setState(() => _agreeError = _agree ? null : 'Anda harus menyetujui syarat & ketentuan.');
    if (!valid || !_agree) return;
    ref.read(authControllerProvider.notifier).savePendingUser(
          PendingUser(
            name: _name.text.trim(),
            email: _email.text.trim(),
            phone: _phone.text.trim(),
            password: _password.text,
          ),
        );
    showShToast(context, 'Data pendaftaran tersimpan. Silakan pilih peran.', ToastType.success);
    context.push('/role-select');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Daftar Akun Baru'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Buat akun Shareasa Anda. Selanjutnya Anda dapat memilih peran sebagai Donatur, UMKM, atau Penerima.',
                style: AppText.bodySm.secondary,
              ),
              const SizedBox(height: 16),
              ShTextField(
                label: 'Nama Lengkap',
                controller: _name,
                hint: 'Contoh: Nadia Kusuma',
                required: true,
                textInputAction: TextInputAction.next,
                validator: Validators.all([Validators.required(), Validators.minLength(3)]),
              ),
              const SizedBox(height: 12),
              ShTextField(
                label: 'Email',
                controller: _email,
                hint: 'nama@email.com',
                required: true,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                validator: Validators.all([Validators.required(), Validators.email()]),
              ),
              const SizedBox(height: 12),
              ShTextField(
                label: 'Nomor WhatsApp / HP',
                controller: _phone,
                hint: '0812-xxxx-xxxx',
                required: true,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                validator: Validators.all([Validators.required(), Validators.phone()]),
              ),
              const SizedBox(height: 12),
              ShTextField(
                label: 'Kata Sandi',
                controller: _password,
                hint: 'Minimal 6 karakter',
                required: true,
                obscure: true,
                textInputAction: TextInputAction.next,
                validator: Validators.all([Validators.required(), Validators.minLength(6)]),
              ),
              const SizedBox(height: 12),
              ShTextField(
                label: 'Konfirmasi Kata Sandi',
                controller: _confirm,
                hint: 'Ulangi kata sandi',
                required: true,
                obscure: true,
                validator: Validators.all([
                  Validators.required(),
                  Validators.matches(() => _password.text),
                ]),
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: () => setState(() {
                  _agree = !_agree;
                  if (_agree) _agreeError = null;
                }),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 24,
                      height: 24,
                      child: Checkbox(
                        value: _agree,
                        onChanged: (v) => setState(() {
                          _agree = v ?? false;
                          if (_agree) _agreeError = null;
                        }),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text('Saya menyetujui ', style: AppText.caption),
                          ShTextLink('Syarat & Ketentuan', style: AppText.caption, onTap: () => context.push('/terms')),
                          Text(' dan ', style: AppText.caption),
                          ShTextLink('Kebijakan Privasi', style: AppText.caption, onTap: () => context.push('/privacy')),
                          Text(' Shareasa.', style: AppText.caption),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (_agreeError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(_agreeError!, style: AppText.micro.error.copyWith(fontSize: 11.5)),
                ),
              const SizedBox(height: 20),
              ShButton(label: 'Lanjut Pilih Peran', block: true, onPressed: _submit),
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('Sudah terdaftar? ', style: AppText.bodySm.secondary),
                  ShTextLink('Masuk di sini', onTap: () => context.go('/login')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
