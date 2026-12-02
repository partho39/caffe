import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../../core/config/subscription_config.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/register_screen.dart';
import '../../features/auth/forgot_password_screen.dart';
import '../../features/dashboard/dashboard_screen.dart';
import '../../features/qr_ordering/customer_ordering_screen.dart';
import '../../features/admin/screens/admin_shell_screen.dart';

/// Listens to Firebase Auth state changes so the router
/// re-evaluates the redirect whenever login/logout happens.
class _AuthNotifier extends ChangeNotifier {
  _AuthNotifier() {
    FirebaseAuth.instance.authStateChanges().listen((_) => notifyListeners());
  }
}

final _authNotifier = _AuthNotifier();

/// Returns true if [path] belongs to the public customer ordering flow.
/// This check is intentionally broad — any segment starting with /order
/// must NEVER be redirected to the login page.
bool _isCustomerOrderPath(String path) =>
    path == '/order' || path.startsWith('/order/');

final GoRouter appRouter = GoRouter(
  /// Start at '/' — the redirect logic below immediately decides where to go.
  initialLocation: '/',

  /// Re-run redirect whenever auth state changes (login / logout).
  refreshListenable: _authNotifier,

  redirect: (context, state) {
    final path = state.uri.path;

    // ── CUSTOMER QR ORDER ROUTES ─────────────────────────────────────────────
    // Any /order path is fully public. Never redirect — not even for a moment.
    if (_isCustomerOrderPath(path)) return null;

    // ── AUTH STATE ───────────────────────────────────────────────────────────
    final user = FirebaseAuth.instance.currentUser;
    final isSuperAdmin =
        user != null && SubscriptionConfig.isSuperAdminEmail(user.email);
    final isAuthRoute =
        path == '/login' || path == '/register' || path == '/forgot-password';

    // Root → send to /admin for super admin, /dashboard for regular users, /login if signed out.
    if (path == '/') {
      if (user == null) return '/login';
      return isSuperAdmin ? '/admin' : '/dashboard';
    }

    // Unauthenticated user trying to reach a protected page → login.
    if (user == null && !isAuthRoute) return '/login';

    // Already-logged-in user hitting auth pages → /admin or /dashboard.
    if (user != null && isAuthRoute && path != '/forgot-password') {
      return isSuperAdmin ? '/admin' : '/dashboard';
    }

    // Super Admin must stay inside Admin Panel (no regular user dashboard features).
    if (isSuperAdmin && path == '/dashboard') {
      return '/admin';
    }

    // Regular users cannot access /admin.
    if (user != null && !isSuperAdmin && path == '/admin') {
      return '/dashboard';
    }

    return null;
  },

  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const LoginScreen(),
    ),
    GoRoute(
      path: '/login',
      builder: (context, state) => const LoginScreen(),
    ),
    GoRoute(
      path: '/register',
      builder: (context, state) => const RegisterScreen(),
    ),
    GoRoute(
      path: '/forgot-password',
      builder: (context, state) => const ForgotPasswordScreen(),
    ),
    GoRoute(
      path: '/dashboard',
      builder: (context, state) => const DashboardScreen(),
    ),
    GoRoute(
      path: '/admin',
      builder: (context, state) => const AdminShellScreen(),
    ),

    // ── PUBLIC CUSTOMER ORDERING (no login required) ─────────────────────────
    // Matches  /#/order/TABLE_ID?card=PROMO
    GoRoute(
      path: '/order/:tableId',
      builder: (context, state) {
        final tableId = state.pathParameters['tableId'] ?? '';
        final cardCode = state.uri.queryParameters['card'] ?? '';
        return CustomerOrderingScreen(tableId: tableId, cardCode: cardCode);
      },
    ),
    // Matches  /#/order  (fallback without tableId)
    GoRoute(
      path: '/order',
      builder: (context, state) {
        final cardCode = state.uri.queryParameters['card'] ?? '';
        return CustomerOrderingScreen(tableId: '', cardCode: cardCode);
      },
    ),
  ],
);
