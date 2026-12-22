import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shareasa_app/core/routing/app_router.dart';
import 'package:shareasa_app/core/routing/role_shell.dart';
import 'package:shareasa_app/features/auth/state/auth_controller.dart';
import 'package:shareasa_app/shared/models/models.dart';

import 'helpers.dart';

void main() {
  testWidgets('Splash tampil saat aplikasi dibuka', (tester) async {
    await pumpShareasa(tester);
    expect(find.text('Shareasa'), findsOneWidget);
    expect(find.text('Mulai Sekarang'), findsOneWidget);
  });

  testWidgets('Onboarding 3 slide lalu ke halaman Masuk', (tester) async {
    await pumpShareasa(tester);
    await tapText(tester, 'Mulai Sekarang');
    expect(find.text('Jembatani Surplus Pangan & Kepedulian'), findsOneWidget);

    await tapText(tester, 'Selanjutnya');
    await tapText(tester, 'Selanjutnya');
    expect(find.text('Masuk ke Shareasa'), findsOneWidget);

    await tapText(tester, 'Masuk ke Shareasa');
    expect(find.text('Selamat Datang'), findsOneWidget);
  });

  testWidgets('Mulai Sekarang → Masuk; form daftar hanya lewat "Daftar Sekarang"', (tester) async {
    await pumpShareasa(tester, prefs: {'shareasa_onboarding_seen': true});
    await tapText(tester, 'Mulai Sekarang');
    expect(find.text('Selamat Datang'), findsOneWidget);
    expect(find.text('Daftar Shareasa'), findsNothing);
    await tapText(tester, 'Daftar Sekarang');
    expect(find.text('Daftar Shareasa'), findsOneWidget);
  });

  testWidgets('Validasi login menampilkan pesan galat', (tester) async {
    await pumpShareasa(tester, prefs: {'shareasa_onboarding_seen': true});
    await tapText(tester, 'Sudah punya akun? Masuk');
    await tapText(tester, 'Masuk');
    expect(find.text('Wajib diisi.'), findsNWidgets(2));
  });

  testWidgets('Halaman Masuk hanya menampilkan demo Pendonasi & UMKM tanpa tombol Penerima atau Portal Admin',
      (tester) async {
    for (final (label, role) in [
      ('Pendonasi', AppRole.donor),
      ('UMKM', AppRole.umkm),
    ]) {
      final container = await pumpShareasa(tester, prefs: {'shareasa_onboarding_seen': true});
      await tapText(tester, 'Sudah punya akun? Masuk');
      expect(find.text('Selamat Datang'), findsOneWidget);
      expect(find.text('Masuk Akun Demo'), findsOneWidget);
      expect(find.text('Pendonasi'), findsOneWidget);
      expect(find.text('UMKM'), findsOneWidget);
      expect(find.text('Penerima'), findsNothing);
      expect(find.text('Portal Khusus Administrator →'), findsNothing);

      await tapText(tester, label);
      final auth = container.read(authControllerProvider);
      expect(auth.isLoggedIn, isTrue);
      expect(auth.isDemo, isTrue);
      expect(auth.role, role);
      expect(find.byType(ShBottomNav), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }

    final adminC = await pumpShareasa(tester, prefs: {'shareasa_onboarding_seen': true});
    await goTo(tester, adminC, '/admin/login');
    expect(find.text('Portal Admin Shareasa'), findsOneWidget);
    expect(find.text('Masuk Demo Admin (Offline)'), findsNothing);
  });

  testWidgets('Form daftar: validasi & isian menyesuaikan peran', (tester) async {
    final c = await pumpShareasa(tester, prefs: {'shareasa_onboarding_seen': true});
    await tapText(tester, 'Sudah punya akun? Masuk');
    await tapText(tester, 'Daftar Sekarang');
    expect(find.text('Daftar Shareasa'), findsOneWidget);

    await tapText(tester, 'Daftar & Kirim Kode OTP');
    // nama, alamat, email, kata sandi, konfirmasi + kecamatan (dropdown)
    expect(find.text('Wajib diisi.'), findsNWidgets(5));
    expect(find.text('Pilih kecamatan tempat tinggal.'), findsOneWidget);
    expect(find.text('Pilih salah satu peran.'), findsOneWidget);
    expect(find.text('Anda harus menyetujui syarat & ketentuan.'), findsOneWidget);
    expect(c.read(routerProvider).state.matchedLocation, '/register', reason: 'belum lanjut ke verifikasi');

    Finder label(String text) => find.textContaining(text, findRichText: true);
    await tapText(tester, 'Penjual / Mitra UMKM');
    expect(label('Nama Usaha / Warung UMKM'), findsOneWidget);
    expect(label('Jam Operasional'), findsOneWidget);
    expect(find.text('Pilih salah satu peran.'), findsNothing);

    await tapText(tester, 'Penerima Manfaat');
    expect(label('Jumlah Anggota Keluarga'), findsOneWidget);
    expect(label('Nama Usaha / Warung UMKM'), findsNothing);
  });
}
