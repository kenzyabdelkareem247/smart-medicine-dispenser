// lib/screens/login_screen.dart
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config.dart';
import '../theme.dart';
import 'home_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passCtrl  = TextEditingController();
  UserRole _role   = UserRole.caregiver;
  bool _loading    = false;
  bool _obscure    = true;
  String _error    = '';

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    setState(() { _loading = true; _error = ''; });
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _emailCtrl.text.trim(),
        password: _passCtrl.text,
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('role', _role.name);
      if (mounted) {
        Navigator.pushReplacement(context,
            MaterialPageRoute(builder: (_) => HomeScreen(role: _role)));
      }
    } on FirebaseAuthException catch (e) {
      setState(() { _error = _authMsg(e.code); });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _register() async {
    setState(() { _loading = true; _error = ''; });
    try {
      await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: _emailCtrl.text.trim(),
        password: _passCtrl.text,
      );
      setState(() => _error = '');
      _showSnack('Account created — you can sign in now');
    } on FirebaseAuthException catch (e) {
      setState(() { _error = _authMsg(e.code); });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _authMsg(String code) => switch (code) {
    'user-not-found'      => 'No account with that email.',
    'wrong-password'      => 'Wrong password.',
    'invalid-email'       => 'Invalid email address.',
    'email-already-in-use'=> 'Email already registered.',
    'weak-password'       => 'Password needs at least 6 characters.',
    'network-request-failed'=> 'Network error — check connection.',
    _                     => code,
  };

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg),
            backgroundColor: AppColors.green));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 40),

              // Logo
              Row(children: [
                Container(
                  width: 44, height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.green,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Center(child: Text('💊', style: TextStyle(fontSize: 22))),
                ),
                const SizedBox(width: 14),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('MedDispenser',
                      style: GoogleFonts.syne(
                          fontSize: 20, fontWeight: FontWeight.w800,
                          color: AppColors.text)),
                  Text('Smart Medicine System',
                      style: GoogleFonts.dmMono(
                          fontSize: 11, color: AppColors.muted)),
                ]),
              ]).animate().fadeIn(duration: 500.ms),

              const SizedBox(height: 48),

              Text('Sign In', style: GoogleFonts.syne(
                  fontSize: 28, fontWeight: FontWeight.w800,
                  color: AppColors.text))
                  .animate().fadeIn(delay: 100.ms),

              const SizedBox(height: 6),
              Text('Select your role then sign in',
                  style: GoogleFonts.dmMono(
                      fontSize: 12, color: AppColors.muted))
                  .animate().fadeIn(delay: 150.ms),

              const SizedBox(height: 28),

              // Role selector
              Text('YOUR ROLE',
                  style: GoogleFonts.dmMono(
                      fontSize: 10, color: AppColors.muted,
                      letterSpacing: 0.8, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Row(children: [
                _RolePill(
                  label: '👩‍⚕️ Caregiver',
                  sub: 'Read + Write',
                  selected: _role == UserRole.caregiver,
                  onTap: () => setState(() => _role = UserRole.caregiver),
                ),
                const SizedBox(width: 10),
                _RolePill(
                  label: '👨‍⚕️ Doctor',
                  sub: 'Read Only',
                  selected: _role == UserRole.doctor,
                  onTap: () => setState(() => _role = UserRole.doctor),
                ),
              ]).animate().fadeIn(delay: 200.ms),

              const SizedBox(height: 24),

              // Email
              Text('EMAIL', style: GoogleFonts.dmMono(
                  fontSize: 10, color: AppColors.muted,
                  letterSpacing: 0.8, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                style: GoogleFonts.dmMono(color: AppColors.text, fontSize: 14),
                decoration: const InputDecoration(
                  hintText: 'you@example.com',
                  prefixIcon: Icon(Icons.email_outlined,
                      color: AppColors.muted, size: 18),
                ),
              ).animate().fadeIn(delay: 250.ms),

              const SizedBox(height: 14),

              // Password
              Text('PASSWORD', style: GoogleFonts.dmMono(
                  fontSize: 10, color: AppColors.muted,
                  letterSpacing: 0.8, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              TextField(
                controller: _passCtrl,
                obscureText: _obscure,
                style: GoogleFonts.dmMono(color: AppColors.text, fontSize: 14),
                onSubmitted: (_) => _signIn(),
                decoration: InputDecoration(
                  hintText: '••••••••',
                  prefixIcon: const Icon(Icons.lock_outline,
                      color: AppColors.muted, size: 18),
                  suffixIcon: IconButton(
                    icon: Icon(_obscure ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                        color: AppColors.muted, size: 18),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
              ).animate().fadeIn(delay: 300.ms),

              if (_error.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(_error,
                    style: GoogleFonts.dmMono(
                        fontSize: 12, color: AppColors.red))
                    .animate().fadeIn(),
              ],

              const SizedBox(height: 24),

              // Sign in button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _loading ? null : _signIn,
                  child: _loading
                      ? const SizedBox(width: 18, height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.black))
                      : const Text('Sign In'),
                ),
              ).animate().fadeIn(delay: 350.ms),

              const SizedBox(height: 14),

              // Register link
              Center(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text("No account? ",
                        style: GoogleFonts.dmMono(
                            fontSize: 12, color: AppColors.muted)),
                    GestureDetector(
                      onTap: _loading ? null : _register,
                      child: Text('Create one',
                          style: GoogleFonts.dmMono(
                              fontSize: 12, color: AppColors.green,
                              fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              ).animate().fadeIn(delay: 400.ms),
            ],
          ),
        ),
      ),
    );
  }
}

class _RolePill extends StatelessWidget {
  final String label, sub;
  final bool selected;
  final VoidCallback onTap;
  const _RolePill({required this.label, required this.sub,
      required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => Expanded(
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.green.withOpacity(0.1)
                  : AppColors.bg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: selected ? AppColors.green : AppColors.border2,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Column(children: [
              Text(label,
                  style: GoogleFonts.syne(
                      fontSize: 13, fontWeight: FontWeight.w700,
                      color: selected ? AppColors.green : AppColors.text)),
              Text(sub,
                  style: GoogleFonts.dmMono(
                      fontSize: 10,
                      color: selected ? AppColors.green.withOpacity(0.7)
                          : AppColors.muted)),
            ]),
          ),
        ),
      );
}
