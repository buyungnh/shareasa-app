import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/pages/forgot_password_page.dart';
import '../../features/auth/pages/login_page.dart';
import '../../features/auth/pages/onboarding_page.dart';
import '../../features/auth/pages/profile_setup_page.dart';
import '../../features/auth/pages/register_page.dart';
import '../../features/auth/pages/role_select_page.dart';
import '../../features/auth/pages/splash_page.dart';
import '../../features/auth/state/auth_controller.dart';
import '../../shared/models/models.dart';
import '../widgets/widgets.dart';
import 'role_shell.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

/// Rute yang bisa dibuka tanpa login.
const _publicRoutes = {
  '/splash',
  '/onboarding',
  '/login',
  '/register',
  '/forgot-password',
  '/role-select',
  '/profile-setup',
  '/help',
  '/about',
  '/terms',
  '/privacy',
};

class _AuthRefresh extends ChangeNotifier {
  void ping() => notifyListeners();
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _AuthRefresh();
  ref.listen(authControllerProvider, (prev, next) {
    if (prev?.isLoggedIn != next.isLoggedIn || prev?.role != next.role) refresh.ping();
  });
  ref.onDispose(refresh.dispose);

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      final loc = state.matchedLocation;
      final isPublic = _publicRoutes.contains(loc);

      if (!auth.isLoggedIn) return isPublic ? null : '/login';
      if (loc == '/home' || loc == '/login' || loc == '/onboarding') return auth.role.homeRoute;

      // Pembatasan akses per peran.
      for (final role in AppRole.values) {
        if (loc.startsWith('/${role.path}/') && role != auth.role) {
          // Bukti penyaluran boleh dibuka UMKM penyalur (seperti prototipe).
          final proofForUmkm = auth.role == AppRole.umkm && loc.endsWith('/proof');
          if (!proofForUmkm) return auth.role.homeRoute;
        }
      }
      return null;
    },
    errorBuilder: (context, state) => Scaffold(
      appBar: const ShTopBar(title: 'Halaman Tidak Ditemukan'),
      body: StateBox(
        icon: Icons.error_outline_rounded,
        variant: StateVariant.error,
        title: 'Rute Tidak Tersedia',
        message: 'Halaman "${state.uri}" tidak ditemukan di Shareasa.',
        actionLabel: 'Kembali ke Beranda',
        onAction: () => context.go('/home'),
      ),
    ),
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashPage()),
      GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingPage()),
      GoRoute(path: '/login', builder: (_, _) => const LoginPage()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterPage()),
      GoRoute(path: '/forgot-password', builder: (_, _) => const ForgotPasswordPage()),
      GoRoute(path: '/role-select', builder: (_, _) => const RoleSelectPage()),
      GoRoute(path: '/profile-setup', builder: (_, _) => const ProfileSetupPage()),
      GoRoute(path: '/home', redirect: (_, _) => '/login'),
      ..._roleShells(),
    ],
  );
});

List<RouteBase> _roleShells() {
  StatefulShellBranch tab(String path, Widget page, [List<RouteBase> routes = const []]) =>
      StatefulShellBranch(
        routes: [GoRoute(path: path, builder: (_, _) => page, routes: routes)],
      );

  return [
    StatefulShellRoute.indexedStack(
      builder: (_, _, shell) => RoleShell(role: AppRole.donor, shell: shell),
      branches: [
        tab('/donor/home', const _Todo('Beranda Donatur')),
        tab('/donor/discover', const _Todo('Donasi')),
        tab('/donor/fidyah', const _Todo('Fidyah')),
        tab('/donor/history', const _Todo('Riwayat')),
        tab('/donor/profile', const _Todo('Profil')),
      ],
    ),
    StatefulShellRoute.indexedStack(
      builder: (_, _, shell) => RoleShell(role: AppRole.umkm, shell: shell),
      branches: [
        tab('/umkm/home', const _Todo('Beranda UMKM')),
        tab('/umkm/products', const _Todo('Produk')),
        tab('/umkm/requests', const _Todo('Permintaan')),
        tab('/umkm/distributions', const _Todo('Distribusi')),
        tab('/umkm/profile', const _Todo('Toko')),
      ],
    ),
    StatefulShellRoute.indexedStack(
      builder: (_, _, shell) => RoleShell(role: AppRole.beneficiary, shell: shell),
      branches: [
        tab('/beneficiary/home', const _Todo('Beranda Penerima')),
        tab('/beneficiary/catalog', const _Todo('Makanan')),
        tab('/beneficiary/history', const _Todo('Permintaan')),
        tab('/beneficiary/profile', const _Todo('Profil')),
      ],
    ),
  ];
}

class _Todo extends StatelessWidget {
  const _Todo(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: ShTopBar(title: title, back: false),
        body: const SizedBox.shrink(),
      );
}
