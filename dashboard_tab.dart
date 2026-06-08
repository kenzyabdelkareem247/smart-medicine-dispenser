// lib/screens/dashboard_tab.dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../config.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/widgets.dart';

class DashboardTab extends StatelessWidget {
  final DeviceStatus? status;
  final List<DoseEvent> events;
  final DoseCounter? counter;
  final UserRole role;
  final VoidCallback onRefill;

  const DashboardTab({
    super.key,
    this.status,
    required this.events,
    this.counter,
    required this.role,
    required this.onRefill,
  });

  @override
  Widget build(BuildContext context) {
    final taken   = events.where((e) => e.event == 'DOSE_TAKEN').length;
    final missed  = events.where((e) => e.event == 'DOSE_MISSED').length;
    final skipped = events.where((e) => e.event == 'DOSE_SKIPPED').length;
    final emerg   = events.where((e) => e.event == 'EMERGENCY').length;
    final adh = (taken + missed) > 0
        ? '${((taken / (taken + missed)) * 100).round()}%' : '—';

    final remaining = counter?.remaining ?? -1;
    final counterColor = remaining <= 0
        ? AppColors.red
        : remaining <= 3 ? AppColors.orange : AppColors.green;

    return RefreshIndicator(
      color: AppColors.green,
      backgroundColor: AppColors.surface,
      onRefresh: () async {},
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [

          // ── Live Status Card ────────────────────────────────
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('LIVE DEVICE STATUS',
                    style: GoogleFonts.dmMono(
                        fontSize: 10, color: AppColors.muted,
                        letterSpacing: 0.8, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                if (status != null) ...[
                  EventBadge(event: status!.event),
                  const SizedBox(height: 10),
                  _InfoRow('Event', status!.event.replaceAll('_', ' ')),
                  _InfoRow('Notes', status!.notes.isEmpty ? '—' : status!.notes),
                  _InfoRow('Time', status!.datetime.isEmpty ? '—' : status!.datetime),
                ] else
                  Text('Connecting…',
                      style: GoogleFonts.dmMono(
                          color: AppColors.muted, fontSize: 12)),
              ],
            ),
          ).animate().fadeIn(duration: 400.ms),

          const SizedBox(height: 16),

          // ── Dose Counter ────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                // Dial
                SizedBox(
                  width: 80, height: 80,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(
                        size: const Size(80, 80),
                        painter: DoseDialPainter(
                          remaining: remaining < 0 ? 0 : remaining,
                          capacity: AppConfig.dispenserCapacity,
                          color: counterColor,
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            remaining < 0 ? '—' : '$remaining',
                            style: GoogleFonts.syne(
                                fontSize: 22, fontWeight: FontWeight.w800,
                                color: counterColor),
                          ),
                          Text('/${AppConfig.dispenserCapacity}',
                              style: GoogleFonts.dmMono(
                                  fontSize: 9, color: AppColors.muted)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('💊 DOSES REMAINING',
                          style: GoogleFonts.dmMono(
                              fontSize: 10, color: AppColors.muted,
                              letterSpacing: 0.8, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      Text(
                        remaining < 0
                            ? 'Counter not set'
                            : remaining <= 0
                                ? '🔴 Empty — refill now!'
                                : remaining <= 3
                                    ? '⚠️ Only $remaining left'
                                    : '✅ $remaining doses ready',
                        style: GoogleFonts.spaceGrotesk(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: counterColor),
                      ),
                      if ((remaining <= 3 || remaining < 0) &&
                          role.canWrite) ...[
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 36,
                          child: ElevatedButton.icon(
                            onPressed: () => _confirmRefill(context),
                            icon: const Icon(Icons.refresh, size: 16),
                            label: const Text('Refilled — Reset'),
                            style: ElevatedButton.styleFrom(
                              textStyle: GoogleFonts.syne(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ).animate().fadeIn(delay: 100.ms),

          const SizedBox(height: 16),

          // ── Stats Grid ──────────────────────────────────────
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.5,
            children: [
              StatCard(label: 'TAKEN',     value: '$taken',  sub: 'confirmed',    color: AppColors.green),
              StatCard(label: 'MISSED',    value: '$missed', sub: 'no action',    color: AppColors.red),
              StatCard(label: 'SKIPPED',   value: '$skipped',sub: 'manually',     color: AppColors.orange),
              StatCard(label: 'ADHERENCE', value: adh,       sub: 'taken/(t+m)',  color: AppColors.blue),
            ],
          ),

          const SizedBox(height: 10),

          StatCard(
            label: 'EMERGENCY',
            value: '$emerg',
            sub: 'alerts triggered',
            color: AppColors.emergency,
          ),
        ],
      ),
    );
  }

  void _confirmRefill(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: AppColors.border)),
        title: Text('Confirm Refill',
            style: GoogleFonts.syne(
                color: AppColors.text, fontWeight: FontWeight.w800)),
        content: Text(
          'Reset counter to ${AppConfig.dispenserCapacity}?\n'
          'Only press after physically refilling the device.',
          style: GoogleFonts.dmMono(color: AppColors.muted, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel',
                style: GoogleFonts.dmMono(color: AppColors.muted)),
          ),
          ElevatedButton(
            onPressed: () { Navigator.pop(context); onRefill(); },
            child: const Text('Reset Counter'),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label, value;
  const _InfoRow(this.label, this.value);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(children: [
          Text('$label: ',
              style: GoogleFonts.dmMono(
                  fontSize: 11, color: AppColors.muted)),
          Expanded(
            child: Text(value,
                style: GoogleFonts.dmMono(
                    fontSize: 11, color: AppColors.text)),
          ),
        ]),
      );
}
