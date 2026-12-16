import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/admin/pages/admin_dashboard_page.dart';
import '../../features/admin/pages/admin_login_page.dart';
import '../../features/admin/pages/admin_marketing_page.dart';
import '../../features/admin/pages/admin_orders_page.dart';
import '../../features/admin/pages/admin_payouts_page.dart';
import '../../features/admin/pages/admin_products_page.dart';
import '../../features/admin/pages/admin_reports_page.dart';
import '../../features/admin/pages/admin_users_page.dart';
import '../../features/admin/widgets/admin_shell.dart';
import '../../features/auth/pages/forgot_password_page.dart';
import '../../features/auth/pages/login_page.dart';
import '../../features/auth/pages/onboarding_page.dart';
import '../../features/auth/pages/signup_verify_page.dart';
import '../../features/auth/pages/register_page.dart';
import '../../features/auth/pages/splash_page.dart';
import '../../features/auth/state/auth_controller.dart';
import '../../features/beneficiary/pages/beneficiary_catalog_pages.dart';
import '../../features/beneficiary/pages/beneficiary_request_pages.dart';
import '../../features/catalog/pages/umkm_detail_page.dart';
import '../../features/chat/pages/chat_pages.dart';
import '../../features/community/pages/community_page.dart';
import '../../features/directory/pages/directory_pages.dart';
import '../../features/donation/pages/cart_page.dart';
import '../../features/donation/pages/donation_confirm_page.dart';
import '../../features/donation/pages/donation_form_page.dart';
import '../../features/donation/pages/donation_summary_page.dart';
import '../../features/donor/pages/donation_proof_page.dart';
import '../../features/donor/pages/donation_status_page.dart';
import '../../features/donor/pages/donation_tracking_page.dart';
import '../../features/donor/pages/donor_discover_page.dart';
import '../../features/donor/pages/donor_food_detail_page.dart';
import '../../features/donor/pages/donor_history_page.dart';
import '../../features/donor/pages/purchase_receipt_page.dart';
import '../../features/donor/pages/umkm_search_page.dart';
import '../../features/donor/pages/donor_home_page.dart';
import '../../features/donor/pages/wishlist_page.dart';
import '../../features/fidyah/pages/fidyah_pages.dart';
import '../../features/info/pages/info_pages.dart';
import '../../features/notification/pages/notification_pages.dart';
import '../../features/map/pages/umkm_map_page.dart';
import '../../features/profile/pages/feedback_page.dart';
import '../../features/profile/pages/profile_pages.dart';
import '../../features/umkm/pages/umkm_analytics_page.dart';
import '../../features/umkm/pages/umkm_distribution_pages.dart';
import '../../features/umkm/pages/umkm_home_page.dart';
import '../../features/umkm/pages/umkm_wallet_page.dart';
import '../../features/umkm/pages/umkm_product_pages.dart';
import '../../shared/models/models.dart';
import '../widgets/widgets.dart';
import 'role_shell.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

/// Rute yang bisa dibuka tanpa login.
const _publicRoutes = {
  '/splash',
  '/onboarding',
  '/login',
  '/admin/login',
  '/register/verify',
  '/register',
  '/forgot-password',
  '/help',
  '/about',
  '/terms',
  '/privacy',
  '/return-policy',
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

      if (!auth.isLoggedIn) {
        if (isPublic) return null;
        return loc.startsWith('/admin') ? '/admin/login' : '/login';
      }
      if (auth.role == AppRole.admin) {
        if (!loc.startsWith('/admin/') || loc == '/admin/login') return '/admin/dashboard';
        return null;
      }
      // Tetap izinkan pengguna biasa membuka halaman /admin/login untuk berpindah akun ke Administrator.
      if (loc == '/admin/login') return null;
      if (loc == '/admin' || loc.startsWith('/admin/')) return auth.role.homeRoute;
      if (loc == '/home' || loc == '/login' || loc == '/onboarding') return auth.role.homeRoute;

      // Pembatasan akses per peran.
      for (final role in AppRole.publicRoles) {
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
      GoRoute(path: '/admin/login', builder: (_, _) => const AdminLoginPage()),
      GoRoute(path: '/admin', redirect: (_, _) => '/admin/dashboard'),
      GoRoute(path: '/admin/payouts', redirect: (_, _) => '/admin/payout-settings'),
      _page('/admin/payout-settings', (_) => const AdminPayoutsPage()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterPage()),
      GoRoute(path: '/register/verify', builder: (_, _) => const SignupVerifyPage()),
      GoRoute(path: '/forgot-password', builder: (_, _) => const ForgotPasswordPage()),
      GoRoute(path: '/home', redirect: (_, _) => '/login'),
      ..._roleShells(),
      // ---- Donatur (layar penuh, tanpa bottom nav)
      _page('/donor/cart', (_) => const CartPage()),
      _page('/donor/wishlist', (_) => const WishlistPage()),
      _page('/donor/umkms', (_) => const UmkmSearchPage()),
      _page('/donor/food/:id', (s) => DonorFoodDetailPage(foodId: s.pathParameters['id']!)),
      _page('/donor/umkm/:id', (s) => UmkmDetailPage(umkmId: s.pathParameters['id']!, viewer: AppRole.donor)),
      _page('/donor/donate/new', (_) => const DonationFormPage()),
      _page('/donor/donate/summary', (_) => const DonationSummaryPage()),
      _page('/donor/donate/confirm', (_) => const DonationConfirmPage()),
      _page('/donor/donation/:id/status', (s) => DonationStatusPage(donationId: s.pathParameters['id']!)),
      _page('/donor/donation/:id/track', (s) => DonationTrackingPage(donationId: s.pathParameters['id']!)),
      _page('/donor/donation/:id/proof', (s) => DonationProofPage(donationId: s.pathParameters['id']!)),
      _page(
        '/donor/receipt',
        (s) => PurchaseReceiptPage(
          orderIds: (s.uri.queryParameters['ids'] ?? '').split(',').where((x) => x.isNotEmpty).toList(),
        ),
      ),
      // ---- UMKM
      _page('/umkm/availability', (_) => const UmkmAvailabilityPage()),
      _page('/umkm/history', (_) => const UmkmHistoryPage()),
      _page('/umkm/wallet', (_) => const UmkmWalletPage()),
      _page('/umkm/analytics', (_) => const UmkmAnalyticsPage()),
      // ---- Penerima
      _page('/beneficiary/search', (_) => const BeneficiarySearchPage()),
      _page('/beneficiary/filters', (_) => const BeneficiaryFiltersPage()),
      _page('/beneficiary/food/:id', (s) => BeneficiaryFoodDetailPage(foodId: s.pathParameters['id']!)),
      _page(
        '/beneficiary/umkm/:id',
        (s) => UmkmDetailPage(umkmId: s.pathParameters['id']!, viewer: AppRole.beneficiary),
      ),
      _page('/beneficiary/request/new', (_) => const RequestFormPage()),
      _page('/beneficiary/request/summary', (_) => const RequestSummaryPage()),
      _page('/beneficiary/request/confirm/:id', (s) => RequestConfirmPage(requestId: s.pathParameters['id']!)),
      _page('/beneficiary/request/:id/status', (s) => RequestStatusPage(requestId: s.pathParameters['id']!)),
      _page('/beneficiary/request/:id/pickup', (s) => PickupInfoPage(requestId: s.pathParameters['id']!)),
      // ---- Pengaturan per peran
      for (final role in AppRole.publicRoles) _page('/${role.path}/settings', (_) => const SettingsPage()),
      // ---- Bersama
      _page('/community', (_) => const CommunityPage()),
      _page('/return-policy', (_) => const ReturnPolicyPage()),
      _page('/notifications', (_) => const NotificationsPage()),
      _page('/feedback', (_) => const FeedbackCenterPage()),
      _page('/admin/reports', (_) => const AdminReportsPage()),
      _page('/notifications/:id', (s) => NotificationDetailPage(notificationId: s.pathParameters['id']!)),
      _page('/chat', (_) => const ChatInboxPage()),
      _page(
        '/chat/:id',
        (s) => ChatRoomPage(
          txId: s.pathParameters['id']!,
          channelParam: s.uri.queryParameters['channel'],
        ),
      ),
      _page(
        '/directory',
        (s) => DirectoryPage(initialTab: s.uri.queryParameters['tab'] == 'vendors' ? 1 : 0),
      ),
      _page('/directory/recipients/:id', (s) => RecipientDetailPage(recipientId: s.pathParameters['id']!)),
      _page('/directory/vendors/:id', (s) => VendorDetailPage(vendorId: s.pathParameters['id']!)),
      _page('/map', (s) => UmkmMapPage(focusUmkmId: s.uri.queryParameters['umkmId'])),
      _page('/help', (s) => HelpPage(initialRole: HelpPage.roleFromQuery(s.uri.queryParameters['role']))),
      _page('/about', (_) => const AboutPage()),
      _page('/terms', (_) => const TermsPage()),
      _page('/privacy', (_) => const PrivacyPage()),
    ],
  );
});

GoRoute _editProfile(AppRole role) => _full('edit', (_) => EditProfilePage(role: role));

/// Rute layar penuh di navigator root (menutupi bottom nav).
GoRoute _page(String path, Widget Function(GoRouterState s) build) => GoRoute(
      path: path,
      parentNavigatorKey: rootNavigatorKey,
      builder: (_, s) => build(s),
    );

/// Sub-rute tab yang tampil layar penuh.
GoRoute _full(String path, Widget Function(GoRouterState s) build) => _page(path, build);

List<RouteBase> _roleShells() {
  StatefulShellBranch tab(String path, Widget page, [List<RouteBase> routes = const []]) =>
      StatefulShellBranch(
        routes: [GoRoute(path: path, builder: (_, _) => page, routes: routes)],
      );

  return [
    StatefulShellRoute.indexedStack(
      builder: (_, _, shell) => RoleShell(role: AppRole.donor, shell: shell),
      branches: [
        tab('/donor/home', const DonorHomePage()),
        tab('/donor/discover', const DonorDiscoverPage()),
        tab('/donor/fidyah', const FidyahInfoPage(), [
          _full('calculator', (_) => const FidyahCalculatorPage()),
          _full('pay', (_) => const FidyahPayPage()),
          _full('summary', (_) => const FidyahSummaryPage()),
          _full('status/:id', (s) => FidyahStatusPage(txId: s.pathParameters['id']!)),
        ]),
        tab('/donor/history', const DonorHistoryPage(), [
          _full(':id', (s) => DonorHistoryDetailPage(donationId: s.pathParameters['id']!)),
        ]),
        tab('/donor/profile', const ProfilePage(role: AppRole.donor), [_editProfile(AppRole.donor)]),
      ],
    ),
    StatefulShellRoute.indexedStack(
      builder: (_, _, shell) => RoleShell(role: AppRole.umkm, shell: shell),
      branches: [
        tab('/umkm/home', const UmkmHomePage()),
        tab('/umkm/products', const UmkmProductsPage(), [
          _full('add', (_) => const UmkmProductFormPage()),
          _full(':id', (s) => UmkmProductDetailPage(productId: s.pathParameters['id']!)),
          _full(':id/edit', (s) => UmkmProductFormPage(productId: s.pathParameters['id']!)),
        ]),
        tab('/umkm/requests', const UmkmRequestsPage(), [
          _full(':id', (s) => UmkmRequestDetailPage(requestId: s.pathParameters['id']!)),
        ]),
        tab('/umkm/distributions', const UmkmDistributionsPage(), [
          _full(':id/status', (s) => UmkmStatusPage(itemId: s.pathParameters['id']!)),
        ]),
        tab('/umkm/profile', const ProfilePage(role: AppRole.umkm), [_editProfile(AppRole.umkm)]),
      ],
    ),
    StatefulShellRoute.indexedStack(
      builder: (_, _, shell) => RoleShell(role: AppRole.beneficiary, shell: shell),
      branches: [
        tab('/beneficiary/home', const BeneficiaryHomePage()),
        tab('/beneficiary/catalog', const BeneficiaryCatalogPage()),
        tab('/beneficiary/history', const BeneficiaryHistoryPage()),
        tab('/beneficiary/profile', const ProfilePage(role: AppRole.beneficiary), [_editProfile(AppRole.beneficiary)]),
      ],
    ),
    StatefulShellRoute.indexedStack(
      builder: (_, _, shell) => AdminShell(shell: shell),
      branches: [
        tab('/admin/dashboard', const AdminDashboardPage()),
        tab('/admin/products', const AdminProductsPage()),
        tab('/admin/orders', const AdminOrdersPage()),
        tab('/admin/marketing', const AdminMarketingPage()),
        tab('/admin/users', const AdminUsersPage()),
      ],
    ),
  ];
}

