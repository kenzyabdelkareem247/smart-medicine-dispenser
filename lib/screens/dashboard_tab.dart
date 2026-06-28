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
  final AdherenceStatus? adherenceStatus;
  final bool adherenceFetched;
  final VoidCallback onRefill;

  const DashboardTab({
    super.key,
    this.status,
    required this.events,
    this.counter,
    required this.role,
    this.adherenceStatus,
    this.adherenceFetched = false,
    required this.onRefill,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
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
      backgroundColor: p.surface,
      onRefresh: () async {},
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [

          // ── Live Status Card ──────────────────────────────────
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
                Text('LIVE DEVICE STATUS',
                    style: GoogleFonts.dmMono(
                        fontSize: 10, color: p.muted,
                        letterSpacing: 0.8, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                if (status != null) ...[
                  EventBadge(event: status!.event),
                  const SizedBox(height: 10),
                  _InfoRow('Event', status!.event.replaceAll('_', ' ')),
                  _InfoRow('Notes', status!.notes.isEmpty ? '—' : status!.notes),
                  _InfoRow('Time', status!.datetime.isEmpty ? '—' : status!.datetime),
                ] else
                  _StatusSkeleton(),
              ],
            ),
          ).animate().fadeIn(duration: 400.ms),

          const SizedBox(height: 16),

          // ── Dose Counter ──────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.border),
            ),
            child: Row(
              children: [
                // Animated dial
                SizedBox(
                  width: 80, height: 80,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      AnimatedDoseDial(
                        remaining: remaining,
                        capacity: AppConfig.dispenserCapacity,
                        color: counterColor,
                        trackColor: p.border2,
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
                                  fontSize: 9, color: p.muted)),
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
                              fontSize: 10, color: p.muted,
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
                        ScaleTap(
                          child: SizedBox(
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
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ).animate().fadeIn(delay: 100.ms),

          const SizedBox(height: 16),

          // ── AI Adherence Risk Card ────────────────────────────
          _AdherenceCard(
            status: adherenceStatus,
            fetched: adherenceFetched,
          ).animate().fadeIn(delay: 150.ms),

          const SizedBox(height: 16),

          // ── Stats Grid ────────────────────────────────────────
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.5,
            children: [
              StatCard(label: 'TAKEN',     value: '$taken',  sub: 'confirmed',   color: AppColors.green),
              StatCard(label: 'MISSED',    value: '$missed', sub: 'no action',   color: AppColors.red),
              StatCard(label: 'SKIPPED',   value: '$skipped',sub: 'manually',    color: AppColors.orange),
              StatCard(label: 'ADHERENCE', value: adh,       sub: 'taken/(t+m)', color: AppColors.blue),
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
        backgroundColor: context.palette.surface,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: context.palette.border)),
        title: Text('Confirm Refill',
            style: GoogleFonts.syne(
                color: context.palette.text, fontWeight: FontWeight.w800)),
        content: Text(
          'Reset counter to ${AppConfig.dispenserCapacity}?\n'
          'Only press after physically refilling the device.',
          style: GoogleFonts.dmMono(
              color: context.palette.muted, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel',
                style: GoogleFonts.dmMono(color: context.palette.muted)),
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

// ── Shimmer skeleton shown while status == null ───────────────
class _StatusSkeleton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _box(p, width: 130, height: 26),
        const SizedBox(height: 10),
        _box(p, height: 11),
        const SizedBox(height: 6),
        _box(p, width: 200, height: 11),
        const SizedBox(height: 6),
        _box(p, width: 160, height: 11),
      ],
    );
  }

  Widget _box(AppPalette p, {double? width, required double height}) =>
      Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: p.surface2,
          borderRadius: BorderRadius.circular(4),
        ),
      )
          .animate(onPlay: (c) => c.repeat())
          .shimmer(duration: 1200.ms, color: p.border2);
}

// ── AI Adherence Risk Card ────────────────────────────────────
class _AdherenceCard extends StatelessWidget {
  final AdherenceStatus? status;
  final bool fetched;
  const _AdherenceCard({this.status, this.fetched = false});

  static Color _labelColor(String label) => switch (label) {
        'good'            => AppColors.green,
        'needs_attention' => AppColors.orange,
        'at_risk'         => AppColors.red,
        _                 => AppColors.blue,
      };

  static String _fmtUpdated(String iso) {
    try {
      final dt = DateTime.parse(iso).toLocal();
      String pad(int n) => n.toString().padLeft(2, '0');
      return '${dt.year}-${pad(dt.month)}-${pad(dt.day)} '
             '${pad(dt.hour)}:${pad(dt.minute)}';
    } catch (_) {
      return iso.isEmpty ? '—' : iso;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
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
            Text('AI ADHERENCE RISK',
                style: GoogleFonts.dmMono(
                    fontSize: 10, color: p.muted,
                    letterSpacing: 0.8, fontWeight: FontWeight.w600)),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: p.surface2,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: p.border2),
              ),
              child: Text('synthetic model',
                  style: GoogleFonts.dmMono(fontSize: 9, color: p.muted)),
            ),
          ]),
          const SizedBox(height: 12),
          if (status != null)
            _AdherenceBody(
              status: status!,
              labelColor: _labelColor(status!.label),
              fmtUpdated: _fmtUpdated,
            )
          else if (!fetched)
            _AdherenceSkeleton()
          else
            _AdherenceEmpty(),
        ],
      ),
    );
  }
}

class _AdherenceBody extends StatelessWidget {
  final AdherenceStatus status;
  final Color labelColor;
  final String Function(String) fmtUpdated;
  const _AdherenceBody({
    required this.status,
    required this.labelColor,
    required this.fmtUpdated,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: labelColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: labelColor.withValues(alpha: 0.35)),
            ),
            child: Text(status.displayLabel,
                style: GoogleFonts.syne(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: labelColor)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: status.score / 100,
                    minHeight: 6,
                    backgroundColor: p.border2,
                    color: labelColor,
                  ),
                ),
                const SizedBox(height: 3),
                Text('${status.score.toStringAsFixed(1)} / 100',
                    style: GoogleFonts.dmMono(fontSize: 9, color: p.muted)),
              ],
            ),
          ),
        ]),
        const SizedBox(height: 8),
        Text('Confidence: ${(status.confidence * 100).toStringAsFixed(1)}%',
            style: GoogleFonts.dmMono(fontSize: 11, color: p.muted)),
        if (status.topFactors.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text('Top factors:',
              style: GoogleFonts.dmMono(
                  fontSize: 10,
                  color: p.muted,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          ...status.topFactors.map(
            (f) => Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('• ',
                      style: GoogleFonts.dmMono(
                          fontSize: 11, color: labelColor)),
                  Expanded(
                    child: Text(f,
                        style: GoogleFonts.dmMono(
                            fontSize: 11, color: p.text)),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 10),
        Text('Updated: ${fmtUpdated(status.updatedAt)}',
            style: GoogleFonts.dmMono(fontSize: 10, color: p.muted)),
      ],
    );
  }
}

class _AdherenceEmpty extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(children: [
        Icon(Icons.info_outline, size: 16, color: p.muted),
        const SizedBox(width: 8),
        Text('No assessment yet — run predict_and_push.py to generate one.',
            style: GoogleFonts.dmMono(fontSize: 11, color: p.muted)),
      ]),
    );
  }
}

class _AdherenceSkeleton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget box({double? width, required double height}) => Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
              color: p.surface2,
              borderRadius: BorderRadius.circular(4)),
        )
            .animate(onPlay: (c) => c.repeat())
            .shimmer(duration: 1200.ms, color: p.border2);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        box(width: 110, height: 28),
        const SizedBox(height: 10),
        box(height: 6),
        const SizedBox(height: 8),
        box(width: 120, height: 11),
        const SizedBox(height: 8),
        box(height: 11),
        const SizedBox(height: 4),
        box(width: 240, height: 11),
        const SizedBox(height: 4),
        box(width: 200, height: 11),
      ],
    );
  }
}

// ── Info Row ──────────────────────────────────────────────────
class _InfoRow extends StatelessWidget {
  final String label, value;
  const _InfoRow(this.label, this.value);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(children: [
          Text('$label: ',
              style: GoogleFonts.dmMono(
                  fontSize: 11, color: context.palette.muted)),
          Expanded(
            child: Text(value,
                style: GoogleFonts.dmMono(
                    fontSize: 11, color: context.palette.text)),
          ),
        ]),
      );
}
