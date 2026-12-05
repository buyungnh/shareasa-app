import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';
import '../../../shared/models/models.dart';
import '../state/auth_controller.dart';
import '../widgets/otp_code_form.dart';

/// Pilihan peran di form Daftar: (peran, judul, keterangan, ikon, warna kotak ikon).
const _roleOptions = [
  (
    AppRole.donor,
    'Donatur / Pembeli Paket',
    'Membeli paket makanan UMKM untuk didonasikan, memantau penyaluran, dan menunaikan fidyah.',
    Icons.card_giftcard_rounded,
    AppColors.tileAmber,
  ),
  (
    AppRole.umkm,
    'Mitra UMKM / Penjual',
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

/// AUTH-04 — Daftar: isi data diri & tempat tinggal, pilih peran, isi email,
/// lalu masukkan kode OTP dari email. Setelah kode cocok, langsung masuk ke beranda peran.
class RegisterPage extends ConsumerStatefulWidget {
  const RegisterPage({super.key});

  @override
  ConsumerState<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends ConsumerState<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _city = TextEditingController();
  final _address = TextEditingController();
  final _store = TextEditingController();
  final _hours = TextEditingController();
  final _household = TextEditingController();
  final _email = TextEditingController();
  AppRole? _role;
  String? _roleError;
  bool _agree = false;
  String? _agreeError;
  bool _loading = false;

  /// Form yang kodenya sudah dikirim (langkah 2) — `null` saat masih mengisi form.
  SignupForm? _pending;
  int _sends = 0;

  /// Akun yang sudah dibuat form ini (per email): peran terkunci di server sejak kode
  /// pertama, dan penanda pendaftaran dipakai lagi saat kode dikirim ulang.
  final _created = <String, ({AppRole role, String signupId})>{};

  /// Email yang ternyata sudah punya akun → ditolak langsung di kolom email.
  final _taken = <String>{};

  @override
  void dispose() {
    for (final c in [_name, _phone, _city, _address, _store, _hours, _household, _email]) {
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
      email: _email.text.trim(),
      name: _name.text.trim(),
      phone: _phone.text.trim(),
      city: _city.text.trim(),
      address: _address.text.trim(),
      storeName: role == AppRole.umkm ? _store.text.trim() : '',
      openHours: role == AppRole.umkm ? _hours.text.trim() : '',
      householdSize: role == AppRole.beneficiary ? (int.tryParse(_household.text) ?? 1) : 1,
    );
  }

  Future<void> _send() async {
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
    final auth = ref.read(authControllerProvider.notifier);
    setState(() => _loading = true);
    try {
      if (_created.containsKey(key)) {
        // Akun ini dibuat form ini saat kode pertama → cukup kirim kode baru.
        await auth.sendLoginOtp(form.email);
      } else {
        await auth.sendSignupOtp(form);
        _created[key] = (role: form.role, signupId: form.signupId);
      }
      if (!mounted) return;
      setState(() {
        _pending = form;
        _sends++;
      });
      showShToast(context, 'Kode OTP telah dikirim ke ${form.email}.', ToastType.success);
    } on EmailAlreadyRegistered catch (e) {
      _markTaken(key, e);
    } on AuthFailure catch (e) {
      if (mounted) showShToast(context, e.message, ToastType.error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Email sudah dipakai akun lain: kembali ke form dan tandai kolom email.
  void _markTaken(String key, AuthFailure e) {
    _taken.add(key);
    _created.remove(key);
    if (!mounted) return;
    setState(() => _pending = null);
    showShToast(context, e.message, ToastType.error);
    WidgetsBinding.instance.addPostFrameCallback((_) => _formKey.currentState?.validate());
  }

  Future<bool> _resend() async {
    try {
      await ref.read(authControllerProvider.notifier).sendLoginOtp(_pending!.email);
      if (mounted) showShToast(context, 'Kode OTP baru telah dikirim.', ToastType.success);
      return true;
    } on AuthFailure catch (e) {
      if (mounted) showShToast(context, e.message, ToastType.error);
      return false;
    }
  }

  Future<void> _verify(String code) async {
    final form = _pending!;
    try {
      final res = await ref.read(authControllerProvider.notifier).verifySignupOtp(form, code);
      if (!mounted) return;
      if (!res.profileSaved) {
        showShToast(
          context,
          'Berhasil masuk, tapi alamat belum tersimpan ke server. Lengkapi lagi di menu Profil.',
          ToastType.warning,
        );
      } else {
        showShToast(context, 'Selamat datang di Shareasa, ${form.name}!', ToastType.success);
      }
      context.go(res.role.homeRoute);
    } on EmailAlreadyRegistered catch (e) {
      _markTaken(form.email.toLowerCase(), e);
    } on AuthFailure catch (e) {
      if (mounted) showShToast(context, e.message, ToastType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pending = _pending;
    return Scaffold(
      backgroundColor: AppColors.bgApp,
      appBar: ShTopBar(title: pending == null ? 'Daftar Shareasa' : 'Verifikasi Email'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        child: pending == null
            ? _formView()
            : OtpCodeForm(
                key: ValueKey(_sends),
                email: pending.email,
                onVerify: _verify,
                onResend: _resend,
                onBack: () => setState(() => _pending = null),
                backLabel: 'Ubah Data Pendaftaran',
              ),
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
          Text(
            'Isi data di bawah, lalu kami kirim kode OTP ke email Anda. Setelah kode dimasukkan, '
            'Anda langsung masuk ke Shareasa.',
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
          ShTextField(
            label: 'Kota / Kecamatan Tempat Tinggal',
            controller: _city,
            hint: 'Contoh: Rungkut, Surabaya',
            required: true,
            textInputAction: TextInputAction.next,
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

          // ---- 3. Email
          _heading('3', 'Email untuk Kode OTP'),
          ShTextField(
            // Key: isian peran/pesan galat di atasnya muncul-hilang; tanpa key, state
            // kolom ini dibuat ulang dan pesan validasinya hilang.
            key: const ValueKey('register-email'),
            label: 'Email',
            controller: _email,
            hint: 'nama@email.com',
            helper: 'Kode OTP sekali pakai dikirim ke email ini. Satu email hanya untuk satu akun.',
            required: true,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            textInputAction: TextInputAction.done,
            validator: Validators.all([
              Validators.required(),
              Validators.email(),
              (v) => _taken.contains((v ?? '').trim().toLowerCase())
                  ? 'Email ini sudah terdaftar. Gunakan email lain.'
                  : null,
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
            label: 'Kirim Kode OTP ke Email',
            icon: Icons.mark_email_unread_outlined,
            block: true,
            loading: _loading,
            onPressed: _send,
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
