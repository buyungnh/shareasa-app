import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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

  testWidgets('Onboarding 3 slide lalu langsung ke form daftar', (tester) async {
    await pumpShareasa(tester);
    await tapText(tester, 'Mulai Sekarang');
    expect(find.text('Jembatani Surplus Pangan & Kepedulian'), findsOneWidget);

    await tapText(tester, 'Selanjutnya');
    await tapText(tester, 'Selanjutnya');
    expect(find.text('Masuk ke Shareasa'), findsOneWidget);

    await tapText(tester, 'Masuk ke Shareasa');
    expect(find.text('Daftar Shareasa'), findsOneWidget);
  });

  testWidgets('Validasi login menampilkan pesan galat', (tester) async {
    await pumpShareasa(tester, prefs: {'shareasa_onboarding_seen': true});
    await tapText(tester, 'Sudah punya akun? Masuk');
    await tapText(tester, 'Masuk');
    expect(find.text('Wajib diisi.'), findsNWidgets(2));
  });

  testWidgets('Login demo membuka dasbor sesuai peran', (tester) async {
    for (final (label, role) in [
      ('Donatur', AppRole.donor),
      ('UMKM', AppRole.umkm),
      ('Penerima', AppRole.beneficiary),
    ]) {
      final container = await pumpShareasa(tester, prefs: {'shareasa_onboarding_seen': true});
      await tapText(tester, 'Sudah punya akun? Masuk');
      await tapText(tester, label);
      final auth = container.read(authControllerProvider);
      expect(auth.isLoggedIn, isTrue);
      expect(auth.role, role);
      expect(find.byType(ShBottomNav), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('Form daftar: validasi & isian menyesuaikan peran', (tester) async {
    await pumpShareasa(tester, prefs: {'shareasa_onboarding_seen': true});
    await tapText(tester, 'Sudah punya akun? Masuk');
    await tapText(tester, 'Daftar Sekarang');
    expect(find.text('Daftar Shareasa'), findsOneWidget);

    await tapText(tester, 'Kirim Kode OTP ke Email');
    expect(find.text('Wajib diisi.'), findsNWidgets(5)); // nama, HP, kota, alamat, email
    expect(find.text('Pilih salah satu peran.'), findsOneWidget);
    expect(find.text('Anda harus menyetujui syarat & ketentuan.'), findsOneWidget);
    expect(find.text('Verifikasi Email'), findsNothing);

    Finder label(String text) => find.textContaining(text, findRichText: true);
    await tapText(tester, 'Mitra UMKM / Penjual');
    expect(label('Nama Usaha / Warung UMKM'), findsOneWidget);
    expect(label('Jam Operasional'), findsOneWidget);
    expect(find.text('Pilih salah satu peran.'), findsNothing);

    await tapText(tester, 'Penerima Manfaat');
    expect(label('Jumlah Anggota Keluarga'), findsOneWidget);
    expect(label('Nama Usaha / Warung UMKM'), findsNothing);
  });
}
