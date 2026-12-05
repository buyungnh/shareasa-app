import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/widgets.dart';
import '../state/auth_controller.dart';

/// AUTH-01 — Splash Screen (kanvas hijau tua).
class SplashPage extends ConsumerWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void start() {
      final auth = ref.read(authControllerProvider);
      if (auth.isLoggedIn) {
        context.go(auth.role.homeRoute);
      } else if (auth.hasAccount) {
        context.go('/login'); // sudah punya akun → cukup masuk, tanpa form
      } else if (auth.onboardingSeen) {
        context.go('/register'); // belum pernah punya akun → form daftar + OTP
      } else {
        context.go('/onboarding');
      }
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment(-0.4, -1),
              end: Alignment(0.4, 1),
              colors: [AppColors.forest950, AppColors.forest900, AppColors.forest700],
              stops: [0, 0.55, 1],
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 40, 28, 32),
              child: Column(
                children: [
                  Opacity(
                    opacity: 0.72,
                    child: Text(
                      'FOOD SHARING & FIDYAH',
                      style: AppText.micro.white.copyWith(letterSpacing: 1.5),
                    ),
                  ),
                  const Spacer(),
                  const AppLogoBox(size: 132, radius: 32, padding: 10),
                  const SizedBox(height: 16),
                  Text(
                    'Shareasa',
                    style: AppText.display.white.copyWith(fontSize: 30, letterSpacing: -0.6),
                  ),
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 255),
                    child: Text(
                      'Menghubungkan donatur, UMKM lokal, dan penerima manfaat dalam satu kebaikan.',
                      textAlign: TextAlign.center,
                      style: AppText.bodySm.copyWith(color: const Color(0xD1FFFFFF)),
                    ),
                  ),
                  const Spacer(),
                  ShButton(
                    label: 'Mulai Sekarang',
                    variant: ShButtonVariant.accent,
                    block: true,
                    trailingIcon: Icons.arrow_forward_rounded,
                    onPressed: start,
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () => context.go('/login'),
                    style: TextButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                      shape: const StadiumBorder(),
                    ),
                    child: Text(
                      'Sudah punya akun? Masuk',
                      style: AppText.body.w700.copyWith(color: const Color(0xDBFFFFFF)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
