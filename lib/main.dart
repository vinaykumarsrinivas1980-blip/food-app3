import 'package:firebase_core/firebase_core.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'app_routes.dart';
import 'firebase_options.dart';
import 'services/auth_service.dart';
import 'services/food_catalog_service.dart';
import 'utils/app_logger.dart';
import 'utils/error_reporter.dart';
import 'screens/forgot_password_screen.dart';
import 'screens/login_screen.dart';
import 'screens/signup_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/welcome_screen.dart';
import 'screens/activity_details_screen.dart';
import 'screens/dashboard_shell.dart';
import 'screens/health_band_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ErrorReporter.install();
  await FoodCatalogService.preloadBroadCatalog();
  if (DefaultFirebaseOptions.isConfigured) {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      AuthService.markFirebaseInitialized(true);
      AppLogger.info('Main', 'Firebase initialized successfully');
    } catch (error, stackTrace) {
      AuthService.markFirebaseInitialized(false);
      AppLogger.warn(
        'Main',
        'Firebase initialization failed; continuing in guest/offline mode',
        error: error,
      );
      AppLogger.debug('Main', 'Firebase init trace: $stackTrace');
    }
  } else {
    AuthService.markFirebaseInitialized(false);
    AppLogger.info(
      'Main',
      'Firebase config omitted; starting in guest/local mode',
    );
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.home});

  final Widget? home;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ARTI Health',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
        pageTransitionsTheme: PageTransitionsTheme(
          builders: {
            TargetPlatform.android: NoTransitionsBuilder(),
            TargetPlatform.iOS: NoTransitionsBuilder(),
            TargetPlatform.linux: NoTransitionsBuilder(),
            TargetPlatform.macOS: NoTransitionsBuilder(),
            TargetPlatform.windows: NoTransitionsBuilder(),
            TargetPlatform.fuchsia: NoTransitionsBuilder(),
          },
        ),
      ),
      home: home ?? const SplashScreen(),
      routes: {
        AppRoutes.welcome: (context) => const WelcomeScreen(),
        AppRoutes.login: (context) => const LoginScreen(),
        AppRoutes.signUp: (context) => const SignUpScreen(),
        AppRoutes.accountRecovery: (context) => const ForgotPasswordScreen(),
        AppRoutes.activity: (context) => const DashboardShell(initialIndex: 1),
        AppRoutes.activityDetails: (context) => const ActivityDetailsScreen(),
        AppRoutes.foodLog: (context) => const DashboardShell(initialIndex: 2),
        AppRoutes.stats: (context) => const DashboardShell(initialIndex: 3),
        AppRoutes.home: (context) => const DashboardShell(),
        AppRoutes.healthBand: (context) => const HealthBandScreen(),
      },
    );
  }
}

class NoTransitionsBuilder extends PageTransitionsBuilder {
  const NoTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return child;
  }
}
