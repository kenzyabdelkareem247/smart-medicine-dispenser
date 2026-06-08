// lib/main.dart
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'config.dart';
import 'theme.dart';
import 'screens/login_screen.dart';
import 'screens/home_screen.dart';

// ── Replace with your google-services.json values ─────────────
// Run: flutterfire configure (recommended)
// Or fill these manually from Firebase Console → Project Settings
const firebaseOptions = FirebaseOptions(
  apiKey:            'YOUR_API_KEY',
  appId:             'YOUR_APP_ID',
  messagingSenderId: 'YOUR_SENDER_ID',
  projectId:         'YOUR_PROJECT_ID',
  databaseURL:       'https://${AppConfig.firebaseHost}',
  storageBucket:     'YOUR_PROJECT_ID.appspot.com',
);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: firebaseOptions);
  runApp(const MedDispenserApp());
}

class MedDispenserApp extends StatelessWidget {
  const MedDispenserApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'MedDispenser',
        theme: AppTheme.dark,
        debugShowCheckedModeBanner: false,
        home: const _AuthGate(),
      );
}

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
    final prefs = await SharedPreferences.getInstance();
    final r = prefs.getString('role') ?? 'caregiver';
    return r == 'doctor' ? UserRole.doctor : UserRole.caregiver;
  }
}
