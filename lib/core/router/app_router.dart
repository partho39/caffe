import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/register_screen.dart';
import '../../features/auth/forgot_password_screen.dart';
import '../../features/dashboard/dashboard_screen.dart';
import '../../features/qr_ordering/customer_ordering_screen.dart';

final GoRouter appRouter = GoRouter(
  initialLocation: '/',
  redirect: (context, state) {
    final user = FirebaseAuth.instance.currentUser;
    final path = state.uri.path;
    final isAuthRoute = path == '/login' || path == '/register' || path == '/forgot-password';
    final isCustomerOrder = path.startsWith('/order');

    if (isCustomerOrder) {
      return null; // Allow customers to order via QR link / loyalty card scan
    }

    if (path == '/') {
      if (user != null) {
        return '/dashboard';
      } else {
        return '/login';
      }
    }

    if (user == null && !isAuthRoute) {
      return '/login';
    }
    if (user != null && isAuthRoute && path != '/forgot-password') {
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
      path: '/order/:tableId',
      builder: (context, state) {
        final tableId = state.pathParameters['tableId'] ?? '';
        final cardCode = state.uri.queryParameters['card'] ?? '';
        return CustomerOrderingScreen(tableId: tableId, cardCode: cardCode);
      },
    ),
    GoRoute(
      path: '/order',
      builder: (context, state) {
        final cardCode = state.uri.queryParameters['card'] ?? '';
        return CustomerOrderingScreen(tableId: '', cardCode: cardCode);
      },
    ),
  ],
);
