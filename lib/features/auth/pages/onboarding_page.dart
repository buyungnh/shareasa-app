import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/widgets.dart';
import '../state/auth_controller.dart';

class _Slide {
  const _Slide(this.badge, this.title, this.desc, this.image);
  final String badge;
  final String title;
  final String desc;
  final String image;
}

const _slides = [
  _Slide(
    'Berbagi Bersama UMKM',
    'Jembatani Surplus Pangan & Kepedulian',
    'Donasikan paket makanan bergizi langsung melalui mitra UMKM lokal terverifikasi di sekitar Anda.',
    'assets/images/food/hero_sharing.svg',
  ),
  _Slide(
    'Fidyah Praktis & Amanah',
    'Hitung & Tunaikan Fidyah Lebih Transparan',
    'Kalkulator Fidyah otomatis, disalurkan menjadi paket makan hangat bagi yang membutuhkan.',
    'assets/images/food/food_fidyah_box.svg',
  ),
  _Slide(
    'Akses Mudah untuk Penerima',
    'Temukan & Ambil Makanan Layak Konsumsi',
    'Penerima manfaat dapat mencari paket makanan terdekat, mengajukan permintaan, dan mengambil dengan kode aman.',
    'assets/images/food/food_nasi_ayam.svg',
  ),
];

/// AUTH-02 — Onboarding (3 slide: Lewati / Kembali / Selanjutnya).
class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  final _controller = PageController();
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await ref.read(authControllerProvider.notifier).completeOnboarding();
    if (!mounted) return;
    // Sudah punya akun di perangkat ini → Masuk; belum → form Daftar + OTP.
    context.go(ref.read(authControllerProvider).hasAccount ? '/login' : '/register');
  }

  void _goTo(int i) => _controller.animateToPage(
        i,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );

  @override
  Widget build(BuildContext context) {
    final slide = _slides[_index];
    final isLast = _index == _slides.length - 1;
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
          child: Column(
            children: [
              Row(
                children: [
                  const AppLogoBox(size: 30, radius: 8, padding: 2, shadow: false),
                  const SizedBox(width: 8),
                  Flexible(child: StatusBadge(slide.badge)),
                  const Spacer(),
                  ShTextLink('Lewati', onTap: _finish, color: AppColors.textMuted),
                ],
              ),
              Expanded(
                child: PageView.builder(
                  controller: _controller,
                  itemCount: _slides.length,
                  onPageChanged: (i) => setState(() => _index = i),
                  itemBuilder: (_, i) => _SlideView(slide: _slides[i]),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _slides.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      height: 8,
                      width: i == _index ? 26 : 8,
                      decoration: BoxDecoration(
                        color: i == _index ? AppColors.forest700 : AppColors.sage200,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  if (_index > 0) ...[
                    ShButton(
                      label: 'Kembali',
                      variant: ShButtonVariant.ghost,
                      onPressed: () => _goTo(_index - 1),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: ShButton(
                      label: isLast ? 'Masuk ke Shareasa' : 'Selanjutnya',
                      block: true,
                      trailingIcon: Icons.arrow_forward_rounded,
                      onPressed: isLast ? _finish : () => _goTo(_index + 1),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SlideView extends StatelessWidget {
  const _SlideView({required this.slide});
  final _Slide slide;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Column(
        children: [
          Container(
            height: 230,
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.forest900,
              borderRadius: BorderRadius.circular(24),
            ),
            child: FoodImage(slide.image, fit: BoxFit.contain, background: Colors.transparent),
          ),
          const SizedBox(height: 20),
          Text(slide.title, textAlign: TextAlign.center, style: AppText.display.copyWith(fontSize: 22)),
          const SizedBox(height: 12),
          Text(slide.desc, textAlign: TextAlign.center, style: AppText.body.secondary),
        ],
      ),
    );
  }
}
