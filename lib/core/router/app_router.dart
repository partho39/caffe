import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../features/auth/login_screen.dart';
import '../../features/dashboard/dashboard_screen.dart';
import '../../features/qr_ordering/customer_ordering_screen.dart';

final GoRouter appRouter = GoRouter(
  initialLocation: '/login',
  redirect: (context, state) {
    final user = FirebaseAuth.instance.currentUser;
    final path = state.uri.path;
    final isLoggingIn = path == '/login';
    final isCustomerOrder = path.startsWith('/order');

    if (isCustomerOrder) {
      return null; // Allow customers to order without admin auth
    }

    if (user == null && !isLoggingIn) {
      return '/login';
    }
    if (user != null && isLoggingIn) {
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
      path: '/dashboard',
      builder: (context, state) => const DashboardScreen(),
    ),
    GoRoute(
      path: '/order/:tableNumber',
      builder: (context, state) {
        final tableNumber = int.tryParse(state.pathParameters['tableNumber'] ?? '1') ?? 1;
        return CustomerOrderingScreen(tableNumber: tableNumber);
      },
    ),
  ],
);
