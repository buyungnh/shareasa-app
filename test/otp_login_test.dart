import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shareasa_app/core/routing/app_router.dart';
import 'package:shareasa_app/core/services/providers.dart';
import 'package:shareasa_app/features/auth/services/auth_service.dart';
import 'package:shareasa_app/features/auth/state/auth_controller.dart';
import 'package:shareasa_app/shared/models/models.dart';
import 'package:shareasa_app/shared/state/app_store.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import 'helpers.dart';

/// Pengganti Supabase Auth: meniru jawaban & kode galat server tanpa mengirim email.
/// Seperti server asli, peran akun dikunci sejak akun dibuat (dari metadata).
class _FakeAuthService extends AuthService {
  _FakeAuthService() : super(null);

  /// email → (id, peran) akun yang sudah ada.
  final accounts = <String, (String, AppRole)>{'toko.uji@contoh.id': ('user-otp', AppRole.umkm)};
  final sent = <String>[];
  final created = <String, Map<String, dynamic>>{};
  final saved = <String, Map<String, Object?>>{};

  @override
  bool get isAvailable => true;

  @override
  Future<void> sendEmailOtp(String email, {bool createUser = false, Map<String, dynamic>? data}) async {
    if (email == 'terlalu.cepat@contoh.id') {
      throw const AuthException(
        'For security purposes, you can only request this after 42 seconds.',
        statusCode: '429',
        code: 'over_email_send_rate_limit',
      );
    }
    if (!accounts.containsKey(email)) {
      if (!createUser) {
        throw const AuthException('Signups not allowed for otp', statusCode: '422', code: 'otp_disabled');
      }
      accounts[email] = ('user-${accounts.length + 1}', AppRole.fromDb(data?['role'] as String?));
      created[email] = data ?? const {};
    }
    sent.add(email);
  }

  @override
  Future<RemoteProfile> verifyEmailOtp(String email, String token) async {
    if (token != '123456') {
      throw const AuthException('Token has expired or is invalid', statusCode: '403', code: 'otp_expired');
    }
    final (id, role) = accounts[email]!;
    return RemoteProfile(id: id, email: email, role: role, name: 'Nama Server');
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

void main() {
  testWidgets('Masuk dengan kode OTP email: kirim, kode salah, kirim ulang, lalu masuk', (tester) async {
    final (c, fake) = await _start(tester);
    await tapText(tester, 'Sudah punya akun? Masuk');
    await tester.enterText(find.byType(TextField).first, 'toko.uji@contoh.id');
    await tapText(tester, 'Masuk dengan Kode OTP Email');
    expect(find.text('Masuk dengan Kode OTP'), findsOneWidget);
    expect(find.text('toko.uji@contoh.id'), findsOneWidget, reason: 'email dari halaman login ikut terisi');

    await tapText(tester, 'Kirim Kode OTP');
    expect(fake.sent, ['toko.uji@contoh.id']);
    expect(find.textContaining('Kode OTP telah dikirim ke toko.uji@contoh.id'), findsOneWidget);
    expect(find.text('Kirim ulang kode dalam 60 detik'), findsOneWidget);

    // Validasi format & kode salah.
    await tester.enterText(find.byType(TextField).first, '12a3');
    await tapText(tester, 'Verifikasi & Masuk');
    expect(find.text('Masukkan kode OTP dari email (minimal 6 angka).'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '000000');
    await tapText(tester, 'Verifikasi & Masuk');
    expect(find.textContaining('Kode OTP salah atau sudah kedaluwarsa'), findsOneWidget);
    expect(c.read(authControllerProvider).isLoggedIn, isFalse);

    // Kirim ulang baru bisa setelah jeda 60 detik.
    expect(find.text('Kirim Ulang Kode'), findsNothing);
    await tester.pump(const Duration(seconds: 61));
    await settle(tester);
    await tapText(tester, 'Kirim Ulang Kode');
    expect(fake.sent, hasLength(2));
    expect(find.text('Kirim ulang kode dalam 60 detik'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, '123456');
    await tapText(tester, 'Verifikasi & Masuk');
    final auth = c.read(authControllerProvider);
    expect(auth.isLoggedIn, isTrue);
    expect(auth.isDemo, isFalse);
    expect(auth.role, AppRole.umkm);
    expect(auth.userId, 'user-otp');
    expect(c.read(appStoreProvider).profileOf(AppRole.umkm).email, 'toko.uji@contoh.id');
    expect(c.read(routerProvider).state.matchedLocation, AppRole.umkm.homeRoute);
  });

  testWidgets('OTP: email belum terdaftar, batas kirim, dan akun demo ditolak dengan pesan jelas', (tester) async {
    final (c, fake) = await _start(tester);
    await goTo(tester, c, '/login/otp');

    Future<void> send(String email) async {
      await tester.enterText(find.byType(TextField).first, email);
      await tapText(tester, 'Kirim Kode OTP');
    }

    await send('bukan-email');
    expect(fake.sent, isEmpty);

    await send('belum.daftar@contoh.id');
    expect(find.textContaining('belum terdaftar di Shareasa'), findsOneWidget);

    await send('terlalu.cepat@contoh.id');
    expect(find.text('Tunggu 42 detik sebelum meminta kode baru.'), findsOneWidget);

    await send('nadia.kusuma@shareasa.id');
    expect(find.textContaining('Akun demo tidak memakai kode OTP'), findsOneWidget);

    expect(fake.sent, isEmpty);
    expect(find.text('Kirim Kode OTP'), findsOneWidget, reason: 'tetap di langkah isi email');
    expect(c.read(authControllerProvider).isLoggedIn, isFalse);
  });

  /// Tutup toast agar tidak menutupi tombol di bagian bawah layar.
  Future<void> dismissToasts(WidgetTester tester) async {
    tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger)).clearSnackBars();
    await settle(tester);
  }

  Future<void> agree(WidgetTester tester) async {
    await tester.ensureVisible(find.byType(Checkbox));
    await settle(tester);
    await tester.tap(find.byType(Checkbox));
    await settle(tester);
  }

  testWidgets('Daftar: isi data diri, pilih peran, isi email, lalu kode OTP → langsung masuk', (tester) async {
    final (c, fake) = await _start(tester);
    await tapText(tester, 'Mulai Sekarang');
    expect(find.text('Daftar Shareasa'), findsOneWidget);

    // Form kosong → galat, belum ada kode yang dikirim.
    await tapText(tester, 'Kirim Kode OTP ke Email');
    expect(find.text('Pilih salah satu peran.'), findsOneWidget);
    expect(find.text('Anda harus menyetujui syarat & ketentuan.'), findsOneWidget);
    expect(fake.sent, isEmpty);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Budi Santoso');
    await tester.enterText(fields.at(1), '081234567890');
    await tester.enterText(fields.at(2), 'Rungkut, Surabaya');
    await tester.enterText(fields.at(3), 'Jl. Kenjeran No. 5, RT 02/RW 03');
    await tester.enterText(fields.at(4), 'budi@contoh.id');
    await tapText(tester, 'Penerima Manfaat');
    await tester.enterText(fields.at(4), '4'); // Jumlah Anggota Keluarga muncul setelah peran dipilih
    await agree(tester);
    await tapText(tester, 'Kirim Kode OTP ke Email');

    // Akun dibuat dengan peran dari form (dipakai trigger handle_new_user).
    expect(fake.created['budi@contoh.id'], {'nama_lengkap': 'Budi Santoso', 'no_hp': '081234567890', 'role': 'penerima'});
    expect(find.text('Verifikasi Email'), findsOneWidget);
    expect(find.textContaining('Kode OTP telah dikirim ke budi@contoh.id. Periksa'), findsOneWidget);
    expect(find.textContaining('sudah terdaftar'), findsNothing);

    await dismissToasts(tester);
    // Kembali mengubah data: isian tetap ada, tapi peran sudah terkunci di server.
    await tapText(tester, 'Ubah Data Pendaftaran');
    expect(find.text('Budi Santoso'), findsOneWidget);
    await tapText(tester, 'Donatur / Pembeli Paket');
    await tapText(tester, 'Kirim Kode OTP ke Email');
    expect(find.textContaining('Peran tidak bisa diganti'), findsOneWidget);
    await dismissToasts(tester);
    await tapText(tester, 'Penerima Manfaat');
    await tapText(tester, 'Kirim Kode OTP ke Email');
    expect(fake.sent, ['budi@contoh.id', 'budi@contoh.id']);
    expect(fake.created, hasLength(1), reason: 'akun tidak dibuat dua kali');

    await tester.enterText(find.byType(TextField).first, '123456');
    await tapText(tester, 'Verifikasi & Masuk');
    final auth = c.read(authControllerProvider);
    expect(auth.isLoggedIn, isTrue);
    expect(auth.isDemo, isFalse);
    expect(auth.role, AppRole.beneficiary);
    expect(c.read(routerProvider).state.matchedLocation, AppRole.beneficiary.homeRoute);
    expect(find.text('Selamat datang di Shareasa, Budi Santoso!'), findsOneWidget);

    final id = fake.accounts['budi@contoh.id']!.$1;
    expect(fake.saved[id], {
      'nama_lengkap': 'Budi Santoso',
      'no_hp': '081234567890',
      'kota': 'Rungkut, Surabaya',
      'alamat': 'Jl. Kenjeran No. 5, RT 02/RW 03',
      'jumlah_keluarga': 4,
    });
    final p = c.read(appStoreProvider).profileOf(AppRole.beneficiary);
    expect((p.name, p.email, p.city, p.address, p.householdSize),
        ('Budi Santoso', 'budi@contoh.id', 'Rungkut, Surabaya', 'Jl. Kenjeran No. 5, RT 02/RW 03', 4));
  });

  testWidgets('Daftar dengan email yang sudah terdaftar: masuk ke akun itu, peran tidak berubah', (tester) async {
    final (c, fake) = await _start(tester);
    await goTo(tester, c, '/register');
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Sari Wulandari');
    await tester.enterText(fields.at(1), '081298765432');
    await tester.enterText(fields.at(2), 'Wonokromo, Surabaya');
    await tester.enterText(fields.at(3), 'Jl. Raya Darmo No. 10');
    await tester.enterText(fields.at(4), 'nadia.kusuma@shareasa.id');
    await tapText(tester, 'Donatur / Pembeli Paket');
    await agree(tester);

    await tapText(tester, 'Kirim Kode OTP ke Email');
    expect(find.textContaining('Email demo tidak bisa dipakai mendaftar'), findsOneWidget);
    await dismissToasts(tester);

    await tester.enterText(fields.at(4), 'toko.uji@contoh.id');
    await tapText(tester, 'Kirim Kode OTP ke Email');
    expect(fake.created, isEmpty);
    expect(find.textContaining('Email ini sudah terdaftar di Shareasa'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, '123456');
    await tapText(tester, 'Verifikasi & Masuk');
    expect(c.read(authControllerProvider).role, AppRole.umkm);
    expect(find.textContaining('sudah terdaftar sebagai ${AppRole.umkm.label}'), findsOneWidget);
    expect(fake.saved['user-otp']!['kota'], 'Wonokromo, Surabaya');
    expect(fake.saved['user-otp']!['jumlah_keluarga'], isNull);
  });
}
