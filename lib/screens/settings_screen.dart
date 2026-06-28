// lib/screens/settings_screen.dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme.dart';
import '../theme_controller.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.controller});
  final ThemeController controller;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_outlined, size: 18, color: p.muted),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // ── Appearance section ──────────────────────────────
          Text('APPEARANCE',
              style: GoogleFonts.dmMono(
                  fontSize: 10, color: p.muted,
                  letterSpacing: 0.9, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),

          ValueListenableBuilder<ThemeMode>(
            valueListenable: controller,
            builder: (_, current, __) => Container(
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: p.border),
              ),
              child: Column(
                children: [
                  _ThemeTile(
                    icon: Icons.brightness_auto_outlined,
                    label: 'System',
                    sub: 'Follows device setting',
                    mode: ThemeMode.system,
                    current: current,
                    onTap: () => controller.setMode(ThemeMode.system),
                    p: p,
                  ),
                  Divider(height: 1, color: p.border),
                  _ThemeTile(
                    icon: Icons.dark_mode_outlined,
                    label: 'Dark',
                    sub: 'Developer / terminal aesthetic',
                    mode: ThemeMode.dark,
                    current: current,
                    onTap: () => controller.setMode(ThemeMode.dark),
                    p: p,
                  ),
                  Divider(height: 1, color: p.border),
                  _ThemeTile(
                    icon: Icons.light_mode_outlined,
                    label: 'Light',
                    sub: 'Off-white, high contrast',
                    mode: ThemeMode.light,
                    current: current,
                    onTap: () => controller.setMode(ThemeMode.light),
                    p: p,
                    isLast: true,
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 32),

          // ── About section ───────────────────────────────────
          Text('ABOUT',
              style: GoogleFonts.dmMono(
                  fontSize: 10, color: p.muted,
                  letterSpacing: 0.9, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Container(
                    width: 36, height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.green,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Center(
                        child: Text('💊', style: TextStyle(fontSize: 18))),
                  ),
                  const SizedBox(width: 12),
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('MedDispenser',
                        style: GoogleFonts.syne(
                            fontSize: 15, fontWeight: FontWeight.w800,
                            color: p.text)),
                    Text('Smart Medicine Dispenser v1.0',
                        style: GoogleFonts.dmMono(
                            fontSize: 10, color: p.muted)),
                  ]),
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeTile extends StatelessWidget {
  const _ThemeTile({
    required this.icon,
    required this.label,
    required this.sub,
    required this.mode,
    required this.current,
    required this.onTap,
    required this.p,
    this.isLast = false,
  });

  final IconData icon;
  final String label;
  final String sub;
  final ThemeMode mode;
  final ThemeMode current;
  final VoidCallback onTap;
  final AppPalette p;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final selected = current == mode;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.vertical(
        top: mode == ThemeMode.system ? const Radius.circular(12) : Radius.zero,
        bottom: isLast ? const Radius.circular(12) : Radius.zero,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(children: [
          Icon(icon,
              size: 20,
              color: selected ? AppColors.green : p.muted),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label,
                  style: GoogleFonts.syne(
                      fontSize: 14, fontWeight: FontWeight.w700,
                      color: selected ? AppColors.green : p.text)),
              Text(sub,
                  style: GoogleFonts.dmMono(
                      fontSize: 10, color: p.muted)),
            ]),
          ),
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 20, height: 20,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? AppColors.green : p.border2,
                width: selected ? 6 : 2,
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
