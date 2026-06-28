// lib/main.dart
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'firebase_options.dart';
import 'config.dart';
import 'theme.dart';
import 'theme_controller.dart';
import 'screens/login_screen.dart';
import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'services/notification_service.dart';
import 'services/firebase_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await NotificationService.instance.init();
  final themeController = ThemeController();
  await themeController.init();
  final prefs = await SharedPreferences.getInstance();
  final seenOnboarding = prefs.getBool('seen_onboarding') ?? false;
  runApp(MedDispenserApp(
    themeController: themeController,
    seenOnboarding: seenOnboarding,
  ));
}

class MedDispenserApp extends StatelessWidget {
  const MedDispenserApp({
    super.key,
    required this.themeController,
    required this.seenOnboarding,
  });
  final ThemeController themeController;
  final bool seenOnboarding;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
        valueListenable: themeController,
        builder: (_, mode, __) => MaterialApp(
          title: 'CareHub',
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: mode,
          debugShowCheckedModeBanner: false,
          // Inject ThemeController into the tree so any screen can read it.
          builder: (ctx, child) => ThemeControllerScope(
            notifier: themeController,
            child: child!,
          ),
          // Named route so _signOut() in home_screen.dart resolves correctly.
          routes: {'/login': (_) => const LoginScreen()},
          home: _OnboardingGate(seen: seenOnboarding),
        ),
      );
}

// ── Onboarding gate ───────────────────────────────────────────
// Shows OnboardingScreen on first launch, _AuthGate thereafter.
// _AuthGate is untouched — this widget just decides which is shown.
class _OnboardingGate extends StatefulWidget {
  const _OnboardingGate({required this.seen});
  final bool seen;

  @override
  State<_OnboardingGate> createState() => _OnboardingGateState();
}

class _OnboardingGateState extends State<_OnboardingGate> {
  late bool _seen;

  @override
  void initState() {
    super.initState();
    _seen = widget.seen;
  }

  void _markSeen() {
    SharedPreferences.getInstance()
        .then((p) => p.setBool('seen_onboarding', true));
    setState(() => _seen = true);
  }

  @override
  Widget build(BuildContext context) => _seen
      ? const _AuthGate()
      : OnboardingScreen(onDone: _markSeen);
}

// ── Auth gate (unchanged) ─────────────────────────────────────
class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: Center(
                child: CircularProgressIndicator(color: AppColors.green),
              ),
            );
          }
          if (snap.data != null) {
            // User signed in — restore saved role
            return FutureBuilder<UserRole>(
              future: _loadRole(),
              builder: (_, rs) => rs.hasData
                  ? HomeScreen(role: rs.data!)
                  : const Scaffold(
                      body: Center(
                        child: CircularProgressIndicator(
                            color: AppColors.green),
                      ),
                    ),
            );
          }
          return const LoginScreen();
        },
      );

  Future<UserRole> _loadRole() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      final storedRole = await FirebaseService().getUserRole(uid);
      if (storedRole != null) {
        // Firebase is the source of truth — refresh the local cache too.
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('role', storedRole);
        return storedRole == 'doctor' ? UserRole.doctor : UserRole.caregiver;
      }
      // Account exists but has no stored role (created before role enforcement).
      // Default to Doctor (read-only) — never silently grant write access.
      return UserRole.doctor;
    }
    // No UID available (offline fallback) — read from local cache.
    final prefs = await SharedPreferences.getInstance();
    final r = prefs.getString('role') ?? 'doctor';
    return r == 'doctor' ? UserRole.doctor : UserRole.caregiver;
  }
}
