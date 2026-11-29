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

  testWidgets('Onboarding 3 slide lalu ke Login', (tester) async {
    await pumpShareasa(tester);
    await tapText(tester, 'Mulai Sekarang');
    expect(find.text('Jembatani Surplus Pangan & Kepedulian'), findsOneWidget);

    await tapText(tester, 'Selanjutnya');
    await tapText(tester, 'Selanjutnya');
    expect(find.text('Masuk ke Shareasa'), findsOneWidget);

    await tapText(tester, 'Masuk ke Shareasa');
    expect(find.text('Selamat Datang'), findsOneWidget);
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

  testWidgets('Pendaftaran: validasi persetujuan & lanjut pilih peran', (tester) async {
    await pumpShareasa(tester, prefs: {'shareasa_onboarding_seen': true});
    await tapText(tester, 'Sudah punya akun? Masuk');
    await tapText(tester, 'Daftar Sekarang');
    expect(find.text('Daftar Akun Baru'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'Budi Santoso');
    await tester.enterText(find.byType(TextFormField).at(1), 'budi@contoh.id');
    await tester.enterText(find.byType(TextFormField).at(2), '081234567890');
    await tester.enterText(find.byType(TextFormField).at(3), 'rahasia1');
    await tester.enterText(find.byType(TextFormField).at(4), 'rahasia1');
    await tapText(tester, 'Lanjut Pilih Peran');
    expect(find.text('Anda harus menyetujui syarat & ketentuan.'), findsOneWidget);

    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tapText(tester, 'Lanjut Pilih Peran');
    expect(find.text('Pilih Peran Anda'), findsOneWidget);

    await tapText(tester, 'Penerima Manfaat');
    await tapText(tester, 'Lanjut Lengkapi Profil');
    expect(find.text('Peran: Penerima Manfaat'), findsOneWidget);
    expect(find.textContaining('Jumlah Anggota Keluarga', findRichText: true), findsOneWidget);
  });
}
