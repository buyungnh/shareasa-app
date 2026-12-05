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
class _FakeAuthService extends AuthService {
  _FakeAuthService() : super(null);

  final sent = <String>[];

  @override
  bool get isAvailable => true;

  @override
  Future<void> sendEmailOtp(String email) async {
    if (email == 'belum.daftar@contoh.id') {
      throw const AuthException('Signups not allowed for otp', statusCode: '422', code: 'otp_disabled');
    }
    if (email == 'terlalu.cepat@contoh.id') {
      throw const AuthException(
        'For security purposes, you can only request this after 42 seconds.',
        statusCode: '429',
        code: 'over_email_send_rate_limit',
      );
    }
    sent.add(email);
  }

  @override
  Future<RemoteProfile> verifyEmailOtp(String email, String token) async {
    if (token != '123456') {
      throw const AuthException('Token has expired or is invalid', statusCode: '403', code: 'otp_expired');
    }
    return RemoteProfile(id: 'user-otp', email: email, role: AppRole.umkm, name: 'Toko Uji OTP');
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
}
