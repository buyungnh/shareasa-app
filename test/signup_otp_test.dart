import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:shareasa_app/core/routing/app_router.dart';
import 'package:shareasa_app/core/services/providers.dart';
import 'package:shareasa_app/features/auth/services/auth_service.dart';
import 'package:shareasa_app/features/auth/state/auth_controller.dart';
import 'package:shareasa_app/shared/models/models.dart';
import 'package:shareasa_app/shared/state/app_store.dart';
import 'package:shareasa_app/shared/widgets/profile_avatar.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import 'helpers.dart';

/// Akun tiruan: id, peran, metadata, kata sandi.
class _Account {
  _Account(this.id, this.role, this.meta, [this.password]);
  final String id;
  final AppRole role;
  final Map<String, dynamic> meta;
  String? password;

  bool get completed => meta['pendaftaran_id'] == null || meta['pendaftaran_selesai'] == true;
}

/// Pengganti Supabase Auth: meniru jawaban & kode galat server tanpa mengirim email.
/// Seperti server asli, peran & metadata akun hanya diisi saat akun pertama dibuat.
class _FakeAuthService extends AuthService {
  _FakeAuthService() : super(null);

  final accounts = <String, _Account>{
    // Akun lama yang dibuat dengan kata sandi (mis. akun uji).
    'akun.lama@contoh.id': _Account('user-lama', AppRole.umkm, {'role': 'umkm'}, 'sandiLama1'),
    // Pendaftaran lewat form yang kodenya tidak pernah dimasukkan.
    'tertunda@contoh.id': _Account('user-tunda', AppRole.beneficiary, {'role': 'penerima', 'pendaftaran_id': 'lama'}),
  };
  final sent = <String>[];
  final created = <String, Map<String, dynamic>>{};
  final saved = <String, Map<String, Object?>>{};
  int signOuts = 0;
  final identity = <(String, String)>[];
  final resetSent = <String>[];
  final avatarUploads = <String>[];
  String? _sessionEmail;

  /// `false` = migration `email_terdaftar` belum diterapkan.
  bool rpcAvailable = true;

  @override
  bool get isAvailable => true;

  @override
  Future<bool?> isEmailRegistered(String email) async =>
      rpcAvailable ? (accounts[email]?.completed ?? false) : null;

  @override
  Future<void> sendSignupOtp(String email, Map<String, dynamic> data) async {
    if (email == 'terlalu.cepat@contoh.id') {
      throw const AuthException(
        'For security purposes, you can only request this after 42 seconds.',
        statusCode: '429',
        code: 'over_email_send_rate_limit',
      );
    }
    if (!accounts.containsKey(email)) {
      accounts[email] = _Account('user-${accounts.length + 1}', AppRole.fromDb(data['role'] as String?), {...data});
      created[email] = data;
    }
    sent.add(email);
  }

  RemoteProfile _profile(String email) {
    final a = accounts[email]!;
    return RemoteProfile(
      id: a.id,
      email: email,
      role: a.role,
      name: 'Nama Server',
      signupId: a.meta['pendaftaran_id'] as String?,
      signupDone: a.meta['pendaftaran_selesai'] == true,
    );
  }

  @override
  Future<RemoteProfile> verifyEmailOtp(String email, String token) async {
    if (token != '123456') {
      throw const AuthException('Token has expired or is invalid', statusCode: '403', code: 'otp_expired');
    }
    _sessionEmail = email;
    return _profile(email);
  }

  @override
  Future<void> completeSignup(String password) async {
    final a = accounts[_sessionEmail]!;
    a.password = password;
    a.meta['pendaftaran_selesai'] = true;
  }

  @override
  Future<RemoteProfile> signIn(String email, String password) async {
    final a = accounts[email];
    if (a == null || a.password != password) {
      throw const AuthException('Invalid login credentials', statusCode: '400', code: 'invalid_credentials');
    }
    _sessionEmail = email;
    return _profile(email);
  }

  @override
  Future<void> saveProfileDetails(
    String id, {
    required String name,
    required String phone,
    required String city,
    required String address,
    int? householdSize,
  }) async {
    saved[id] = {'nama_lengkap': name, 'no_hp': phone, 'kota': city, 'alamat': address, 'jumlah_keluarga': householdSize};
  }

  @override
  Future<String> uploadAvatar(XFile file) async {
    avatarUploads.add(file.path);
    return 'https://contoh.supabase.co/storage/v1/object/public/avatars/u/avatar-1.jpg';
  }

  @override
  Future<void> removeAvatar() async => avatarUploads.add('hapus');

  @override
  Future<void> sendPasswordReset(String email) async => resetSent.add(email);

  @override
  Future<void> resetPasswordWithCode({required String email, required String code, required String newPassword}) async {
    final a = accounts[email];
    if (code != '123456' || a == null) {
      throw const AuthException('Token has expired or is invalid', statusCode: '403', code: 'otp_expired');
    }
    if (a.password == newPassword) {
      throw const AuthException('New password should be different from the old password.', code: 'same_password');
    }
    a.password = newPassword;
  }

  @override
  Future<String?> syncAuthIdentity({required String name, required String phone}) async {
    identity.add((name, phone));
    return 'ok';
  }

  @override
  Future<void> signOut() async {
    signOuts++;
    _sessionEmail = null;
  }
}

Future<(ProviderContainer, _FakeAuthService)> _start(WidgetTester tester) async {
  final fake = _FakeAuthService();
  final c = await pumpShareasa(
    tester,
    prefs: {'shareasa_onboarding_seen': true},
    overrides: [authServiceProvider.overrideWithValue(fake)],
  );
  return (c, fake);
}

String _loc(ProviderContainer c) => c.read(routerProvider).state.matchedLocation;

/// Tutup toast agar tidak menutupi tombol di bagian bawah layar.
Future<void> _dismissToasts(WidgetTester tester) async {
  tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger)).clearSnackBars();
  await settle(tester);
}

Future<void> _agree(WidgetTester tester) async {
  await tester.ensureVisible(find.byType(Checkbox));
  await settle(tester);
  await tester.tap(find.byType(Checkbox));
  await settle(tester);
}

/// Isi form daftar. Urutan kolom teks sebelum peran dipilih: nama, HP, alamat, email,
/// kata sandi, konfirmasi (kecamatan lewat dropdown).
Future<Finder> _fillForm(
  WidgetTester tester, {
  required String email,
  required String role,
  String name = 'Sari Wulandari',
  String password = 'rahasia123',
}) async {
  final fields = find.byType(TextFormField);
  await tester.enterText(fields.at(0), name);
  await tester.enterText(fields.at(1), '081298765432');
  await tester.enterText(fields.at(2), 'Jl. Raya Darmo No. 10');
  await tester.enterText(fields.at(3), email);
  await tester.enterText(fields.at(4), password);
  await tester.enterText(fields.at(5), password);
  // Kecamatan Surabaya dipilih dari dropdown.
  final district = find.byType(DropdownButtonFormField<String>);
  await settle(tester);
  await Scrollable.ensureVisible(tester.element(district), alignment: 0.5);
  await settle(tester);
  await tester.tap(district);
  await settle(tester);
  await tester.tap(find.text('Gubeng').last);
  await settle(tester);
  await tapText(tester, role);
  return fields;
}

void main() {
  testWidgets('Daftar 2 langkah: form → Verifikasi Email (OTP) → masuk; berikutnya masuk dengan kata sandi',
      (tester) async {
    final (c, fake) = await _start(tester);
    // Layar pembuka → Masuk; form Daftar hanya lewat "Daftar Sekarang".
    await tapText(tester, 'Mulai Sekarang');
    expect(_loc(c), '/login');
    await tapText(tester, 'Daftar Sekarang');
    expect(_loc(c), '/register');
    expect(find.text('Daftar Shareasa'), findsOneWidget);

    // Form kosong → galat, belum ada kode yang dikirim.
    await tapText(tester, 'Daftar & Kirim Kode OTP');
    expect(find.text('Pilih salah satu peran.'), findsOneWidget);
    expect(find.text('Anda harus menyetujui syarat & ketentuan.'), findsOneWidget);
    expect(fake.sent, isEmpty);

    final fields = await _fillForm(tester, email: 'budi@contoh.id', role: 'Penerima Manfaat', name: 'Budi Santoso');
    await tester.enterText(fields.at(3), '4'); // Jumlah Anggota Keluarga muncul setelah peran dipilih
    await _agree(tester);
    await tapText(tester, 'Daftar & Kirim Kode OTP');

    // Langkah 2 di halaman terpisah. Akun dibuat dengan peran dari form.
    expect(_loc(c), '/register/verify');
    expect(find.textContaining('Kode OTP telah dikirim ke budi@contoh.id. Periksa'), findsOneWidget);
    final meta = fake.created['budi@contoh.id']!;
    expect(meta, containsPair('nama_lengkap', 'Budi Santoso'));
    expect(meta, containsPair('role', 'penerima'));
    expect(meta['pendaftaran_id'], matches(RegExp(r'^[0-9a-f]{32}$')));
    expect(meta.containsKey('password'), isFalse, reason: 'kata sandi tidak dikirim sebagai metadata');

    await tester.enterText(find.byType(TextField).first, '000000');
    await tapText(tester, 'Verifikasi & Masuk');
    expect(find.textContaining('Kode OTP salah atau sudah kedaluwarsa'), findsOneWidget);
    expect(c.read(authControllerProvider).isLoggedIn, isFalse);
    await _dismissToasts(tester);

    // Kembali ke form: isian tetap ada, peran terkunci sejak kode pertama.
    await tapText(tester, 'Ubah Data Pendaftaran');
    expect(_loc(c), '/register');
    expect(find.text('Budi Santoso'), findsOneWidget);
    await tapText(tester, 'Pembeli / Donatur');
    await tapText(tester, 'Daftar & Kirim Kode OTP');
    expect(find.textContaining('Peran tidak bisa diganti'), findsOneWidget);
    await _dismissToasts(tester);
    await tapText(tester, 'Penerima Manfaat');
    await tapText(tester, 'Daftar & Kirim Kode OTP');
    expect(_loc(c), '/register/verify');
    expect(fake.sent, ['budi@contoh.id', 'budi@contoh.id']);
    expect(fake.created, hasLength(1), reason: 'akun tidak dibuat dua kali');

    await tester.enterText(find.byType(TextField).first, '123456');
    await tapText(tester, 'Verifikasi & Masuk');
    final auth = c.read(authControllerProvider);
    expect(auth.isLoggedIn, isTrue);
    expect(auth.isDemo, isFalse);
    expect(auth.role, AppRole.beneficiary);
    expect(auth.pendingSignup, isNull, reason: 'isian form (termasuk kata sandi) dihapus dari state');
    expect(_loc(c), AppRole.beneficiary.homeRoute);
    expect(find.text('Pendaftaran berhasil. Selamat datang, Budi Santoso!'), findsOneWidget);
    expect(fake.accounts['budi@contoh.id']!.password, 'rahasia123');
    expect(fake.identity, [('Budi Santoso', '081298765432')], reason: 'Display name & Phone Supabase Auth terisi');
    expect(fake.saved[fake.accounts['budi@contoh.id']!.id], {
      'nama_lengkap': 'Budi Santoso',
      'no_hp': '081298765432',
      'kota': 'Gubeng, Surabaya',
      'alamat': 'Jl. Raya Darmo No. 10',
      'jumlah_keluarga': 4,
    });
    final p = c.read(appStoreProvider).profileOf(AppRole.beneficiary);
    expect((p.name, p.email, p.city, p.householdSize), ('Budi Santoso', 'budi@contoh.id', 'Gubeng, Surabaya', 4));

    // Keluar lalu masuk lagi dengan email + kata sandi, tanpa OTP.
    await c.read(authControllerProvider.notifier).logout();
    await goTo(tester, c, '/login');
    expect(find.text('Masuk dengan Kode OTP Email'), findsNothing);
    await tester.enterText(find.byType(TextField).at(0), 'budi@contoh.id');
    await tester.enterText(find.byType(TextField).at(1), 'rahasia123');
    await tapText(tester, 'Masuk');
    expect(c.read(authControllerProvider).isLoggedIn, isTrue);
    expect(c.read(authControllerProvider).role, AppRole.beneficiary);
    expect(fake.sent, hasLength(2), reason: 'masuk tidak mengirim kode OTP');
    expect(fake.identity, hasLength(2), reason: 'saat masuk, identitas Supabase Auth ikut disinkronkan');

    // Setelah keluar, layar pembuka mengarah ke Masuk, bukan form daftar.
    await c.read(authControllerProvider.notifier).logout();
    await goTo(tester, c, '/splash');
    await tapText(tester, 'Mulai Sekarang');
    expect(_loc(c), '/login', reason: 'sudah punya akun tidak diarahkan ke form daftar');
  });

  testWidgets('Daftar: email yang sudah terdaftar ditolak sebelum kode dikirim', (tester) async {
    final (c, fake) = await _start(tester);
    await goTo(tester, c, '/register');
    final fields = await _fillForm(tester, email: 'nadia.kusuma@shareasa.id', role: 'Pembeli / Donatur');
    await _agree(tester);

    await tapText(tester, 'Daftar & Kirim Kode OTP');
    expect(find.textContaining('Email demo tidak bisa dipakai mendaftar'), findsOneWidget);
    await _dismissToasts(tester);

    await tester.enterText(fields.at(3), 'akun.lama@contoh.id');
    await tapText(tester, 'Daftar & Kirim Kode OTP');
    expect(find.textContaining('Email ini sudah terdaftar. Gunakan email lain untuk akun baru'), findsOneWidget);
    expect(find.text('Email ini sudah terdaftar. Gunakan email lain.'), findsOneWidget, reason: 'galat di kolom email');
    expect(fake.sent, isEmpty, reason: 'tidak ada email kode ke pemilik akun lama');
    expect(_loc(c), '/register');
    await _dismissToasts(tester);

    await tester.enterText(fields.at(3), 'terlalu.cepat@contoh.id');
    await tapText(tester, 'Daftar & Kirim Kode OTP');
    expect(find.text('Tunggu 42 detik sebelum meminta kode baru.'), findsOneWidget);
    await _dismissToasts(tester);

    await tester.enterText(fields.at(3), 'sari.baru@contoh.id');
    await tapText(tester, 'Daftar & Kirim Kode OTP');
    expect(fake.created.keys, ['sari.baru@contoh.id']);
    expect(_loc(c), '/register/verify');
  });

  testWidgets('Daftar: tanpa fungsi cek di server, email lama tetap ditolak setelah kode cocok', (tester) async {
    final (c, fake) = await _start(tester);
    fake.rpcAvailable = false;
    await goTo(tester, c, '/register');
    await _fillForm(tester, email: 'akun.lama@contoh.id', role: 'Pembeli / Donatur');
    await _agree(tester);

    await tapText(tester, 'Daftar & Kirim Kode OTP');
    expect(_loc(c), '/register/verify');
    await tester.enterText(find.byType(TextField).first, '123456');
    await tapText(tester, 'Verifikasi & Masuk');

    expect(fake.signOuts, 1, reason: 'sesi akun lama langsung ditutup');
    expect(c.read(authControllerProvider).isLoggedIn, isFalse);
    expect(fake.accounts['akun.lama@contoh.id']!.password, 'sandiLama1', reason: 'kata sandi akun lama tidak diubah');
    expect(fake.saved, isEmpty, reason: 'profil akun lama tidak diubah');
    expect(_loc(c), '/register');
    expect(find.text('Email ini sudah terdaftar. Gunakan email lain.'), findsOneWidget);
  });

  testWidgets('Daftar: pendaftaran lama yang kodenya tidak pernah dimasukkan bisa diulang', (tester) async {
    final (c, fake) = await _start(tester);
    await goTo(tester, c, '/register');
    await _fillForm(tester, email: 'tertunda@contoh.id', role: 'Penerima Manfaat');
    await tester.enterText(find.byType(TextFormField).at(3), '2');
    await _agree(tester);

    await tapText(tester, 'Daftar & Kirim Kode OTP');
    expect(_loc(c), '/register/verify');
    expect(fake.created, isEmpty, reason: 'akun tertunda dipakai lagi, bukan dibuat baru');
    await tester.enterText(find.byType(TextField).first, '123456');
    await tapText(tester, 'Verifikasi & Masuk');

    expect(c.read(authControllerProvider).isLoggedIn, isTrue);
    expect(c.read(authControllerProvider).role, AppRole.beneficiary);
    expect(fake.accounts['tertunda@contoh.id']!.password, 'rahasia123');
    expect(fake.accounts['tertunda@contoh.id']!.completed, isTrue);
  });

  testWidgets('Lupa kata sandi: kode angka → kata sandi baru → masuk dengan kata sandi baru', (tester) async {
    final (c, fake) = await _start(tester);
    await goTo(tester, c, '/login');
    await tapText(tester, 'Lupa kata sandi?');
    expect(find.text('Lupa Kata Sandi'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'akun.lama@contoh.id');
    await tapText(tester, 'Kirim Kode Pemulihan');
    expect(fake.resetSent, ['akun.lama@contoh.id']);
    expect(find.text('Kirim ulang kode dalam 60 detik'), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '000000');
    await tester.enterText(fields.at(1), 'sandiBaru9');
    await tester.enterText(fields.at(2), 'sandiBaru9');
    await tapText(tester, 'Simpan Kata Sandi Baru');
    expect(find.textContaining('Kode OTP salah atau sudah kedaluwarsa'), findsOneWidget);
    expect(fake.accounts['akun.lama@contoh.id']!.password, 'sandiLama1');
    await _dismissToasts(tester);

    await tester.enterText(fields.at(0), '123456');
    await tapText(tester, 'Simpan Kata Sandi Baru');
    expect(fake.accounts['akun.lama@contoh.id']!.password, 'sandiBaru9');
    expect(_loc(c), '/login');
    expect(c.read(authControllerProvider).isLoggedIn, isFalse);

    await tester.enterText(find.byType(TextField).at(0), 'akun.lama@contoh.id');
    await tester.enterText(find.byType(TextField).at(1), 'sandiBaru9');
    await tapText(tester, 'Masuk');
    expect(c.read(authControllerProvider).isLoggedIn, isTrue);
    expect(c.read(authControllerProvider).role, AppRole.umkm);
  });

  testWidgets('Foto profil: akun asli diunggah ke Storage, akun demo hanya pratinjau lokal', (tester) async {
    final (c, fake) = await _start(tester);
    await goTo(tester, c, '/login');
    await tester.enterText(find.byType(TextField).at(0), 'akun.lama@contoh.id');
    await tester.enterText(find.byType(TextField).at(1), 'sandiLama1');
    await tapText(tester, 'Masuk');
    expect(c.read(authControllerProvider).role, AppRole.umkm);

    await goTo(tester, c, '/umkm/profile');
    await tester.tap(find.byType(ProfileAvatar));
    await settle(tester);
    expect(find.text('Ambil dari Kamera'), findsOneWidget);
    expect(find.text('Pilih dari Galeri'), findsOneWidget);
    expect(find.text('Hapus Foto'), findsNothing, reason: 'belum ada foto');
    Navigator.of(tester.element(find.text('Ambil dari Kamera'))).pop();
    await settle(tester);

    final auth = c.read(authControllerProvider.notifier);
    await auth.changeAvatar(XFile('foto.jpg'));
    expect(fake.avatarUploads, ['foto.jpg']);
    expect(c.read(appStoreProvider).profileOf(AppRole.umkm).avatarUrl, startsWith('https:'));
    await auth.removeAvatar();
    expect(c.read(appStoreProvider).profileOf(AppRole.umkm).avatarUrl, isNull);

    // Akun demo: tidak ke server.
    await auth.logout();
    auth.loginDemo(AppRole.donor);
    await auth.changeAvatar(XFile('lokal.jpg'));
    expect(c.read(appStoreProvider).profileOf(AppRole.donor).avatarUrl, 'lokal.jpg');
    expect(fake.avatarUploads, ['foto.jpg', 'hapus']);
  });
}
