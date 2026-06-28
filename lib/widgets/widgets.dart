// lib/widgets/widgets.dart
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme.dart';

// ── Stat Card ────────────────────────────────────────────────
class StatCard extends StatelessWidget {
  final String label;
  final String value;
  final String sub;
  final Color color;
  const StatCard({
    super.key,
    required this.label,
    required this.value,
    required this.sub,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.border),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color.withValues(alpha: 0.06), Colors.transparent],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 2,
            width: 32,
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Text(label,
              style: GoogleFonts.dmMono(
                  fontSize: 10, color: p.muted,
                  letterSpacing: 0.8, fontWeight: FontWeight.w500)),
          const SizedBox(height: 6),
          Text(value,
              style: GoogleFonts.syne(
                  fontSize: 28, fontWeight: FontWeight.w800, color: color)),
          const SizedBox(height: 4),
          Text(sub,
              style: GoogleFonts.dmMono(fontSize: 10, color: p.muted)),
        ],
      ),
    ).animate().fadeIn(duration: 400.ms).slideY(begin: 0.1);
  }
}

// ── Section Header ───────────────────────────────────────────
class SectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const SectionHeader({super.key, required this.title, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Text(title,
                style: GoogleFonts.dmMono(
                    fontSize: 11,
                    color: context.palette.muted,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.9)),
            const Spacer(),
            if (trailing != null) trailing!,
          ],
        ),
      );
}

// ── Live Status Badge ────────────────────────────────────────
class EventBadge extends StatelessWidget {
  final String event;
  const EventBadge({super.key, required this.event});

  @override
  Widget build(BuildContext context) {
    final color = AppColors.eventColor(event);
    final label = event.replaceAll('_', ' ');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(label,
          style: GoogleFonts.dmMono(
              fontSize: 12, color: color, fontWeight: FontWeight.w600,
              letterSpacing: 0.5)),
    );
  }
}

// ── Event Row ────────────────────────────────────────────────
class EventRow extends StatelessWidget {
  final String event;
  final String notes;
  final String datetime;
  final String doseLabel;
  final bool isLate;
  final String delayLabel;

  const EventRow({
    super.key,
    required this.event,
    this.notes = '',
    this.datetime = '',
    this.doseLabel = '',
    this.isLate = false,
    this.delayLabel = '',
  });

  @override
  Widget build(BuildContext context) {
    final color = AppColors.eventColor(event);
    final lbl = event.replaceAll('_', ' ');
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: context.palette.surface2,
        borderRadius: BorderRadius.circular(8),
        border: Border(left: BorderSide(color: color, width: 3)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(lbl,
                style: GoogleFonts.dmMono(
                    fontSize: 9, color: Colors.black,
                    fontWeight: FontWeight.w600)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (delayLabel.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 7, vertical: 2),
                    margin: const EdgeInsets.only(bottom: 3),
                    decoration: BoxDecoration(
                      color: (isLate ? AppColors.orange : AppColors.green)
                          .withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: (isLate ? AppColors.orange : AppColors.green)
                            .withValues(alpha: 0.3),
                      ),
                    ),
                    child: Text(delayLabel,
                        style: GoogleFonts.dmMono(
                            fontSize: 9,
                            color: isLate ? AppColors.orange : AppColors.green,
                            fontWeight: FontWeight.w600)),
                  ),
                if (doseLabel.isNotEmpty)
                  Text(doseLabel,
                      style: GoogleFonts.dmMono(
                          fontSize: 9, color: AppColors.green)),
              ],
            ),
          ),
          Text(datetime,
              style: GoogleFonts.dmMono(
                  fontSize: 9, color: context.palette.muted),
              textAlign: TextAlign.right),
        ],
      ),
    ).animate().fadeIn(duration: 300.ms).slideX(begin: -0.05);
  }
}

// ── Dose Counter Dial ────────────────────────────────────────
class DoseDialPainter extends CustomPainter {
  final int remaining;
  final int capacity;
  final Color color;
  final Color trackColor;

  DoseDialPainter({
    required this.remaining,
    required this.capacity,
    required this.color,
    this.trackColor = AppColors.border2,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final r = cx - 8;
    const stroke = 8.0;

    // Background arc
    canvas.drawArc(
      Rect.fromCircle(center: Offset(cx, cy), radius: r),
      -1.5708, 6.2832, false,
      Paint()
        ..color = trackColor
        ..strokeWidth = stroke
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );

    // Filled arc
    final pct = capacity > 0 ? remaining / capacity : 0.0;
    if (pct > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: Offset(cx, cy), radius: r),
        -1.5708, 6.2832 * pct, false,
        Paint()
          ..color = color
          ..strokeWidth = stroke
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(DoseDialPainter old) =>
      old.remaining != remaining ||
      old.color != color ||
      old.trackColor != trackColor;
}

// ── Animated Dose Dial ────────────────────────────────────────
// Tweens the remaining count so the arc animates on change.
class AnimatedDoseDial extends StatelessWidget {
  final int remaining;
  final int capacity;
  final Color color;
  final Color trackColor;

  const AnimatedDoseDial({
    super.key,
    required this.remaining,
    required this.capacity,
    required this.color,
    required this.trackColor,
  });

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(end: (remaining < 0 ? 0 : remaining).toDouble()),
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeOutCubic,
        builder: (_, value, __) => CustomPaint(
          size: const Size(80, 80),
          painter: DoseDialPainter(
            remaining: value.round(),
            capacity: capacity,
            color: color,
            trackColor: trackColor,
          ),
        ),
      );
}

// ── Press-Scale Wrapper ───────────────────────────────────────
// Wraps any child with a subtle scale-down on press.
// Does NOT intercept taps — child handles its own onPressed.
class ScaleTap extends StatefulWidget {
  const ScaleTap({super.key, required this.child});
  final Widget child;

  @override
  State<ScaleTap> createState() => _ScaleTapState();
}

class _ScaleTapState extends State<ScaleTap> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        child: AnimatedScale(
          scale: _pressed ? 0.96 : 1.0,
          duration: const Duration(milliseconds: 80),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      );
}

// ── Loading Indicator ─────────────────────────────────────────
class AppLoader extends StatelessWidget {
  const AppLoader({super.key});
  @override
  Widget build(BuildContext context) => const Center(
        child: CircularProgressIndicator(
          color: AppColors.green,
          strokeWidth: 2,
        ),
      );
}

// ── Error Tile ────────────────────────────────────────────────
class ErrorTile extends StatelessWidget {
  final String message;
  const ErrorTile({super.key, required this.message});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.red.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.red.withValues(alpha: 0.2)),
        ),
        child: Text(message,
            style: GoogleFonts.dmMono(fontSize: 12, color: AppColors.red)),
      );
}
