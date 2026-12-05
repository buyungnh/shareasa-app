import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/data/surabaya_directory.dart';
import '../../../shared/models/models.dart';
import '../state/auth_controller.dart';
import 'signup_verify_page.dart';

/// Pilihan peran di form Daftar: (peran, judul, keterangan, ikon, warna kotak ikon).
const _roleOptions = [
  (
    AppRole.donor,
    'Pembeli / Donatur',
    'Membeli paket makanan UMKM untuk didonasikan, memantau penyaluran, dan menunaikan fidyah.',
    Icons.card_giftcard_rounded,
    AppColors.tileAmber,
  ),
  (
    AppRole.umkm,
    'Penjual / Mitra UMKM',
    'Menjual makanan: kelola katalog, ketersediaan porsi, dan permintaan donasi masuk.',
    Icons.storefront_outlined,
    AppColors.tileMint,
  ),
  (
    AppRole.beneficiary,
    'Penerima Manfaat',
    'Temukan makanan layak konsumsi terdekat, ajukan permintaan, dan ambil di lokasi.',
    Icons.favorite_border_rounded,
    AppColors.tileRose,
  ),
];

/// AUTH-04 — Daftar (langkah 1 dari 2): data diri & tempat tinggal, peran, email &
/// kata sandi. Setelah dikirim, kode OTP dikirim ke email baru dan pengguna lanjut ke
/// halaman Verifikasi Email (langkah 2, [SignupVerifyPage]).
class RegisterPage extends ConsumerStatefulWidget {
  const RegisterPage({super.key});

  @override
  ConsumerState<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends ConsumerState<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _store = TextEditingController();
  final _hours = TextEditingController();
  final _household = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String? _district;
  AppRole? _role;
  String? _roleError;
  bool _agree = false;
  String? _agreeError;
  bool _loading = false;

  /// Akun yang sudah dibuat form ini (per email): peran terkunci di server sejak kode
  /// pertama, dan penanda pendaftaran dipakai lagi bila form dikirim ulang.
  final _created = <String, ({AppRole role, String signupId})>{};

  /// Email yang ternyata sudah punya akun → ditolak langsung di kolom email.
  final _taken = <String>{};

  @override
  void dispose() {
    for (final c in [_name, _phone, _address, _store, _hours, _household, _email, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  SignupForm _form() {
    final role = _role!;
    final email = _email.text.trim();
    return SignupForm(
      signupId: _created[email.toLowerCase()]?.signupId ?? SignupForm.newSignupId(),
      role: role,
      email: email,
      password: _password.text,
      name: _name.text.trim(),
      phone: _phone.text.trim(),
      city: '$_district, Surabaya',
      address: _address.text.trim(),
      storeName: role == AppRole.umkm ? _store.text.trim() : '',
      openHours: role == AppRole.umkm ? _hours.text.trim() : '',
      householdSize: role == AppRole.beneficiary ? (int.tryParse(_household.text) ?? 1) : 1,
    );
  }

  Future<void> _submit() async {
    final valid = _formKey.currentState!.validate();
    final key = _email.text.trim().toLowerCase();
    final locked = _created[key]?.role;
    setState(() {
      _roleError = switch (_role) {
        null => 'Pilih salah satu peran.',
        final r when locked != null && locked != r =>
          'Kode untuk email ini sudah dikirim dengan peran ${locked.label}. Peran tidak bisa diganti; '
              'pilih ${locked.label} atau gunakan email lain.',
        _ => null,
      };
      _agreeError = _agree ? null : 'Anda harus menyetujui syarat & ketentuan.';
    });
    if (!valid || _roleError != null || !_agree) {
      showShToast(context, 'Masih ada data yang perlu dilengkapi.', ToastType.warning);
      return;
    }

    final form = _form();
    setState(() => _loading = true);
    try {
      await ref.read(authControllerProvider.notifier).startSignup(form);
      _created[key] = (role: form.role, signupId: form.signupId);
    } on EmailAlreadyRegistered catch (e) {
      _markTaken(key, e);
      return;
    } on AuthFailure catch (e) {
      if (mounted) showShToast(context, e.message, ToastType.error);
      return;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
    if (!mounted) return;
    showShToast(context, 'Kode OTP telah dikirim ke ${form.email}.', ToastType.success);
    // Langkah 2: halaman Verifikasi Email. Kembali dengan hasil `taken` bila email
    // ternyata milik akun lain.
    final result = await context.push<String>('/register/verify');
    if (result == SignupVerifyPage.emailTaken) _markTaken(key, const EmailAlreadyRegistered());
  }

  /// Email sudah dipakai akun lain: tandai kolom email dan tampilkan galat.
  void _markTaken(String key, AuthFailure e) {
    _taken.add(key);
    _created.remove(key);
    if (!mounted) return;
    showShToast(context, e.message, ToastType.error);
    _formKey.currentState?.validate();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: const ShTopBar(title: 'Daftar Shareasa'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        child: _formView(),
      ),
    );
  }

  Widget _heading(String number, String title) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: AppColors.forest700, shape: BoxShape.circle),
              child: Text(number, style: AppText.micro.white.copyWith(fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(title, style: AppText.section)),
          ],
        ),
      );

  Widget _formView() {
    final role = _role;
    const gap = SizedBox(height: 12);
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SignupSteps(current: 1),
          const SizedBox(height: 14),
          Text(
            'Isi data di bawah. Setelah itu kami kirim kode OTP ke email Anda untuk verifikasi. '
            'Berikutnya Anda cukup masuk dengan email dan kata sandi.',
            style: AppText.bodySm.secondary,
          ),
          const SizedBox(height: 18),

          // ---- 1. Data diri & tempat tinggal
          _heading('1', 'Data Diri & Tempat Tinggal'),
          ShTextField(
            label: 'Nama Lengkap',
            controller: _name,
            hint: 'Contoh: Nadia Kusuma',
            required: true,
            autofillHints: const [AutofillHints.name],
            textInputAction: TextInputAction.next,
            validator: Validators.all([Validators.required(), Validators.minLength(3)]),
          ),
          gap,
          ShTextField(
            label: 'Nomor WhatsApp / HP',
            controller: _phone,
            hint: '0812-xxxx-xxxx',
            required: true,
            keyboardType: TextInputType.phone,
            autofillHints: const [AutofillHints.telephoneNumber],
            textInputAction: TextInputAction.next,
            validator: Validators.all([Validators.required(), Validators.phone()]),
          ),
          gap,
          // Scope aplikasi: Surabaya saja → pilih kecamatan, disimpan sebagai "<Kecamatan>, Surabaya".
          ShDropdown<String>(
            label: 'Kecamatan Tempat Tinggal (Surabaya)',
            value: _district ?? '',
            items: SurabayaDirectory.districts,
            hint: 'Pilih kecamatan',
            required: true,
            validator: (v) => v == null || v.isEmpty ? 'Pilih kecamatan tempat tinggal.' : null,
            onChanged: (v) => setState(() => _district = v),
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
          const SizedBox(height: 22),

          // ---- 2. Peran
          _heading('2', 'Anda Bergabung Sebagai?'),
          for (final (r, title, desc, icon, tile) in _roleOptions) ...[
            OptionCard(
              selected: role == r,
              alignTop: true,
              onTap: () => setState(() {
                _role = r;
                _roleError = null;
              }),
              leading: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: tile,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: AppShadows.xs,
                ),
                child: Icon(icon, size: 22, color: AppColors.forest700),
              ),
              title: title,
              subtitle: desc,
            ),
            const SizedBox(height: 10),
          ],
          if (_roleError != null)
            Text(_roleError!, style: AppText.micro.error.copyWith(fontSize: 11.5)),
          if (role == AppRole.umkm) ...[
            gap,
            ShTextField(
              label: 'Nama Usaha / Warung UMKM',
              controller: _store,
              hint: 'Contoh: Warung Bu Sari',
              required: true,
              validator: Validators.required(),
            ),
            gap,
            ShTextField(
              label: 'Jam Operasional',
              controller: _hours,
              hint: '07.00 – 20.00 WIB',
              required: true,
              validator: Validators.required(),
            ),
          ],
          if (role == AppRole.beneficiary) ...[
            gap,
            ShTextField(
              label: 'Jumlah Anggota Keluarga',
              controller: _household,
              hint: 'Contoh: 4',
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
          const SizedBox(height: 22),

          // ---- 3. Akun. Key: isian peran/pesan galat di atas muncul-hilang; tanpa key,
          // state kolom di bawah ini dibuat ulang dan pesan validasinya hilang.
          _heading('3', 'Email & Kata Sandi'),
          ShTextField(
            key: const ValueKey('register-email'),
            label: 'Email',
            controller: _email,
            hint: 'nama@email.com',
            helper: 'Kode OTP verifikasi dikirim ke email ini. Satu email hanya untuk satu akun.',
            required: true,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            textInputAction: TextInputAction.next,
            validator: Validators.all([
              Validators.required(),
              Validators.email(),
              (v) => _taken.contains((v ?? '').trim().toLowerCase())
                  ? 'Email ini sudah terdaftar. Gunakan email lain.'
                  : null,
            ]),
          ),
          gap,
          ShTextField(
            key: const ValueKey('register-password'),
            label: 'Kata Sandi',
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
          gap,
          ShTextField(
            key: const ValueKey('register-confirm'),
            label: 'Konfirmasi Kata Sandi',
            controller: _confirm,
            hint: 'Ulangi kata sandi',
            required: true,
            obscure: true,
            textInputAction: TextInputAction.done,
            validator: Validators.all([
              Validators.required(),
              Validators.matches(() => _password.text),
            ]),
          ),
          const SizedBox(height: 14),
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
          ShButton(
            label: 'Daftar & Kirim Kode OTP',
            trailingIcon: Icons.arrow_forward_rounded,
            block: true,
            loading: _loading,
            onPressed: _submit,
          ),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('Sudah punya akun? ', style: AppText.bodySm.secondary),
              ShTextLink('Masuk di sini', onTap: () => context.go('/login')),
            ],
          ),
        ],
      ),
    );
  }
}

/// Penanda langkah Daftar: 1 Isi Data → 2 Verifikasi Email.
class SignupSteps extends StatelessWidget {
  const SignupSteps({super.key, required this.current});

  final int current;

  @override
  Widget build(BuildContext context) {
    Widget step(int n, String label) {
      final active = n <= current;
      return Expanded(
        child: Row(
          children: [
            Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active ? AppColors.forest700 : AppColors.sage100,
                shape: BoxShape.circle,
              ),
              child: n < current
                  ? const Icon(Icons.check_rounded, size: 14, color: AppColors.white)
                  : Text(
                      '$n',
                      style: AppText.micro.copyWith(
                        fontWeight: FontWeight.w700,
                        color: active ? AppColors.white : AppColors.forest700,
                      ),
                    ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: (n == current ? AppText.caption.w700 : AppText.caption),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );
    }

    return Row(
      children: [
        step(1, 'Isi Data Diri'),
        const SizedBox(width: 8),
        step(2, 'Verifikasi Email'),
      ],
    );
  }
}
