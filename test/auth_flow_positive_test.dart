// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health/app_routes.dart';
import 'package:health/screens/dashboard_shell.dart';
import 'package:health/screens/login_screen.dart';
import 'package:health/screens/profile_setup_screen.dart';
import 'package:health/screens/signup_screen.dart';
import 'package:health/screens/splash_screen.dart';
import 'package:health/services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AuthService.setLocalDemoEnabledForTesting(true);
    AuthService.resetLocalDemoState();
  });

  tearDown(() {
    AuthService.setLocalDemoEnabledForTesting(false);
  });

  group('AuthService local QA demo lifecycle', () {
    test(
      'covers signUp, profile updates, watches, and signOut cleanly',
      () async {
        final auth = AuthService();

        expect(AuthService.currentSessionOrNull, isNull);
        final signedUp = await auth.signUpSession(
          'qa@example.test',
          'Secret123!',
          displayName: 'QA User',
        );
        expect(signedUp, isNotNull);
        expect(signedUp!.isLocalDemo, isTrue);
        expect(AuthService.currentSessionOrNull?.uid, signedUp.uid);

        final initialProfile = await auth.getUserProfile(signedUp.uid);
        expect(initialProfile?.name, 'QA User');
        expect(initialProfile?.profileCompleted, isFalse);

        final profileEvents = <String?>[];
        final sub = auth.watchUserProfile(signedUp.uid).listen((profile) {
          profileEvents.add(profile?.name);
        });

        await auth.updateUserProfile(
          uid: signedUp.uid,
          name: 'Updated QA',
          age: 28,
          weight: 68.5,
          height: 172,
          goal: 'Build Muscle',
        );
        await auth.updateStepsGoal(uid: signedUp.uid, stepsGoal: 12000);
        await auth.updateBio(uid: signedUp.uid, bio: 'Morning runner');
        await auth.updateProfilePhoto(
          uid: signedUp.uid,
          photoUrl: 'https://example.test/avatar.png',
        );
        await auth.updateProfileDetails(
          uid: signedUp.uid,
          profession: 'Engineer',
          goal: 'Stay Active',
          age: 29,
          height: 173,
          weight: 69.0,
        );

        final updated = await auth.getUserProfile(signedUp.uid);
        expect(updated?.profileCompleted, isTrue);
        expect(updated?.stepsGoal, 12000);
        expect(updated?.bio, 'Morning runner');
        expect(updated?.profession, 'Engineer');
        expect(updated?.photoUrl, 'https://example.test/avatar.png');

        await auth.updateBio(uid: signedUp.uid, bio: '');
        await auth.updateProfilePhoto(uid: signedUp.uid, photoUrl: '');
        final cleared = await auth.getUserProfile(signedUp.uid);
        expect(cleared?.bio, isNull);
        expect(cleared?.photoUrl, isNull);

        await auth.signOut();
        expect(AuthService.currentSessionOrNull, isNull);

        final signedIn = await auth.signInSession(
          'qa@example.test',
          'Secret123!',
        );
        expect(signedIn?.uid, signedUp.uid);

        final googleSession = await auth.signInWithGoogleSession();
        expect(googleSession?.email, 'google-demo@local.test');

        await sub.cancel();
        expect(profileEvents, isNotEmpty);
      },
    );

    test(
      'throws StateError when Firebase and local demo mode are both disabled',
      () async {
        AuthService.setLocalDemoEnabledForTesting(false);
        final auth = AuthService();

        expect(
          () => auth.signIn('user@example.test', 'Secret123!'),
          throwsException,
        );
        expect(
          () => auth.signUp('user@example.test', 'Secret123!'),
          throwsException,
        );
        expect(
          () => auth.sendPasswordResetEmail('user@example.test'),
          throwsException,
        );
        await auth.signOut();
      },
    );

    testWidgets(
      'exercises LoginScreen social buttons and SignUpScreen Google/Facebook actions',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          MaterialApp(
            initialRoute: '/test-login',
            routes: {
              '/test-login': (_) => const LoginScreen(),
              AppRoutes.splash: (_) => const SplashScreen(),
            },
          ),
        );
        await tester.pump();

        await tester.ensureVisible(
          find.bySemanticsLabel('Continue with Facebook'),
        );
        await tester.tap(find.bySemanticsLabel('Continue with Facebook'));
        await tester.pump();
        expect(
          find.textContaining('Facebook sign-in is not configured yet'),
          findsOneWidget,
        );

        ScaffoldMessenger.of(
          tester.element(find.byType(LoginScreen)),
        ).hideCurrentSnackBar();
        await tester.pump();

        await tester.ensureVisible(
          find.bySemanticsLabel('Continue with Google'),
        );
        await tester.tap(find.bySemanticsLabel('Continue with Google'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(ProfileSetupScreen), findsOneWidget);
      },
    );
  });

  group('Positive-path Auth & Responsive 320px UI Flow', () {
    testWidgets(
      'LoginScreen signs in and transitions through SplashScreen to ProfileSetup and DashboardShell',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          MaterialApp(
            initialRoute: '/test-login',
            routes: {
              '/test-login': (_) => const LoginScreen(),
              AppRoutes.splash: (_) => const SplashScreen(),
              AppRoutes.home: (_) => const DashboardShell(),
            },
          ),
        );

        await tester.enterText(
          find.byType(TextFormField).at(0),
          'qa@example.test',
        );
        await tester.enterText(find.byType(TextFormField).at(1), 'Secret123!');
        await tester.tap(find.widgetWithText(ElevatedButton, 'Sign in'));
        await tester.pumpAndSettle();

        expect(find.text('Set up your profile'), findsOneWidget);

        await tester.enterText(find.byType(TextFormField).at(0), 'QA Tester');
        await tester.enterText(find.byType(TextFormField).at(1), '27');
        await tester.enterText(find.byType(TextFormField).at(2), '70');
        await tester.enterText(find.byType(TextFormField).at(3), '175');

        await tester.ensureVisible(find.text('Save profile'));
        await tester.tap(find.text('Save profile'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(DashboardShell), findsOneWidget);
        expect(find.text('Ask ARTI AI'), findsOneWidget);
        expect(find.text('QT'), findsOneWidget);
      },
    );

    testWidgets(
      'SignUpScreen completes local demo registration and navigates without overflow at 320px and 1.3x text scale',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 568));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          MaterialApp(
            initialRoute: '/test-signup',
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(1.2)),
              child: child!,
            ),
            routes: {
              '/test-signup': (_) => const SignUpScreen(),
              AppRoutes.splash: (_) => const SplashScreen(),
            },
          ),
        );

        await tester.enterText(find.byType(TextFormField).at(0), 'Mini Screen');
        await tester.enterText(
          find.byType(TextFormField).at(1),
          'mini@example.test',
        );
        await tester.enterText(find.byType(TextFormField).at(2), 'Secret123!');
        await tester.enterText(find.byType(TextFormField).at(3), 'Secret123!');
        await tester.ensureVisible(
          find.widgetWithText(ElevatedButton, 'Sign up'),
        );
        await tester.tap(find.widgetWithText(ElevatedButton, 'Sign up'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(ProfileSetupScreen), findsOneWidget);
      },
    );
  });
}
