import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/models/models.dart';
import '../../../shared/state/app_store.dart';
import '../state/auth_controller.dart';

/// AUTH-07 — Lengkapi Profil Awal (field menyesuaikan peran) → buat akun Supabase.
class ProfileSetupPage extends ConsumerStatefulWidget {
  const ProfileSetupPage({super.key});

  @override
  ConsumerState<ProfileSetupPage> createState() => _ProfileSetupPageState();
}

class _ProfileSetupPageState extends ConsumerState<ProfileSetupPage> {
  final _formKey = GlobalKey<FormState>();
  late final AppRole _role;
  late final TextEditingController _name, _store, _phone, _city, _address, _hours, _household;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    final auth = ref.read(authControllerProvider);
    _role = auth.role;
    final pending = auth.pendingUser;
    // Akun baru mulai dengan form kosong; data contoh hanya dipakai bila tanpa pendaftaran.
    final base = pending == null ? ref.read(appStoreProvider).profileOf(_role) : null;
    _name = TextEditingController(text: pending?.name ?? base?.name ?? '');
    _store = TextEditingController(text: base?.storeName ?? '');
    _phone = TextEditingController(text: pending?.phone ?? base?.phone ?? '');
    _city = TextEditingController(text: base?.city ?? '');
    _address = TextEditingController(text: base?.address ?? '');
    _hours = TextEditingController(text: base?.openHours ?? '');
    _household = TextEditingController(text: '${base?.householdSize ?? 3}');
  }

  @override
  void dispose() {
    for (final c in [_name, _store, _phone, _city, _address, _hours, _household]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final loggedIn = await ref.read(authControllerProvider.notifier).finishRegistration(
            (p) => p.copyWith(
              name: _name.text.trim(),
              phone: _phone.text.trim(),
              city: _city.text.trim(),
              address: _address.text.trim(),
              storeName: _role == AppRole.umkm ? _store.text.trim() : null,
              openHours: _role == AppRole.umkm ? _hours.text.trim() : null,
              householdSize: _role == AppRole.beneficiary ? int.tryParse(_household.text) : null,
            ),
          );
      if (!mounted) return;
      if (loggedIn) {
        showShToast(context, 'Profil berhasil disiapkan!', ToastType.success);
        context.go(_role.homeRoute);
      } else {
        await showShModal<void>(
          context,
          title: 'Verifikasi Email Anda',
          body: Text(
            'Akun berhasil dibuat. Kami telah mengirim tautan verifikasi ke email Anda — buka tautan tersebut, lalu masuk kembali.',
            style: AppText.body.secondary,
          ),
          actionsBuilder: (ctx) => [
            Expanded(
              child: ShButton(label: 'Ke Halaman Masuk', onPressed: () => Navigator.of(ctx).pop()),
            ),
          ],
        );
        if (mounted) context.go('/login');
      }
    } on AuthFailure catch (e) {
      if (mounted) showShToast(context, e.message, ToastType.error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isUmkm = _role == AppRole.umkm;
    final isBen = _role == AppRole.beneficiary;
    const gap = SizedBox(height: 12);
    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Lengkapi Profil Awal'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(alignment: Alignment.centerLeft, child: StatusBadge('Peran: ${_role.label}')),
              const SizedBox(height: 12),
              ShTextField(
                label: 'Nama Lengkap',
                controller: _name,
                required: true,
                validator: Validators.all([Validators.required(), Validators.minLength(3)]),
              ),
              if (isUmkm) ...[
                gap,
                ShTextField(
                  label: 'Nama Usaha / Warung UMKM',
                  controller: _store,
                  required: true,
                  validator: Validators.required(),
                ),
              ],
              gap,
              ShTextField(
                label: 'Nomor Telepon',
                controller: _phone,
                required: true,
                keyboardType: TextInputType.phone,
                validator: Validators.all([Validators.required(), Validators.phone()]),
              ),
              gap,
              ShTextField(
                label: 'Kota / Kecamatan',
                controller: _city,
                hint: 'Contoh: Buahbatu, Bandung',
                required: true,
                validator: Validators.required(),
              ),
              gap,
              ShTextField(
                label: 'Alamat Lengkap',
                controller: _address,
                hint: 'Nama jalan, RT/RW, patokan',
                required: true,
                maxLines: 3,
                minLines: 3,
                validator: Validators.all([Validators.required(), Validators.minLength(8)]),
              ),
              if (isUmkm) ...[
                gap,
                ShTextField(
                  label: 'Jam Operasional',
                  controller: _hours,
                  hint: '07.00 – 20.00 WIB',
                  required: true,
                  validator: Validators.required(),
                ),
              ],
              if (isBen) ...[
                gap,
                ShTextField(
                  label: 'Jumlah Anggota Keluarga',
                  controller: _household,
                  required: true,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: Validators.all([
                    Validators.required(),
                    Validators.minNumber(1),
                    Validators.maxNumber(15),
                  ]),
                ),
              ],
              const SizedBox(height: 20),
              ShButton(label: 'Simpan & Masuk Dasbor', block: true, loading: _loading, onPressed: _submit),
            ],
          ),
        ),
      ),
    );
  }
}
