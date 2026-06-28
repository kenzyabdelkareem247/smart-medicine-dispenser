// lib/screens/onboarding_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme.dart';
import '../widgets/widgets.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;

  static const _pages = [
    _PageData(
      accent: AppColors.green,
      icon: _AdherenceIcon(),
      headline: 'Never miss a dose',
      body:
          'Real-time adherence tracking keeps every pill accounted for. '
          'Know instantly whether a dose was taken, skipped, or missed.',
    ),
    _PageData(
      accent: AppColors.blue,
      icon: _ScheduleIcon(),
      headline: 'Stay on schedule',
      body:
          'Manage dose times in seconds. The full event log shows exactly '
          'what happened and when — with late-dose delay badges.',
    ),
    _PageData(
      accent: AppColors.purple,
      icon: _AnalyticsIcon(),
      headline: 'Read the patterns',
      body:
          'Charts, streaks, punctuality scores, and a plain-English '
          'behaviour verdict help caregivers and doctors spot trends early.',
    ),
  ];

  void _next() {
    if (_page < 2) {
      _controller.nextPage(
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeInOut);
    } else {
      widget.onDone();
    }
  }

  void _back() => _controller.previousPage(
      duration: const Duration(milliseconds: 350), curve: Curves.easeInOut);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final data = _pages[_page];

    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Column(
          children: [
            // Skip
            Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: TextButton(
                  onPressed: widget.onDone,
                  child: Text('Skip',
                      style: GoogleFonts.dmMono(
                          fontSize: 12, color: p.muted)),
                ),
              ),
            ),

            // Pages
            Expanded(
              child: PageView.builder(
                controller: _controller,
                onPageChanged: (i) => setState(() => _page = i),
                itemCount: 3,
                itemBuilder: (_, i) => _OnboardingPage(
                  data: _pages[i],
                  p: p,
                ),
              ),
            ),

            // Dot indicator
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(3, (i) {
                  final active = i == _page;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOut,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: active ? 22 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: active
                          ? data.accent
                          : data.accent.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  );
                }),
              ),
            ),

            // Navigation buttons
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
              child: Row(
                children: [
                  if (_page > 0)
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _back,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: p.text,
                          side: BorderSide(color: p.border2),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                          textStyle: GoogleFonts.syne(
                              fontWeight: FontWeight.w700, fontSize: 14),
                        ),
                        child: const Text('Back'),
                      ),
                    )
                  else
                    const Spacer(),
                  if (_page > 0) const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ScaleTap(
                      child: ElevatedButton(
                        onPressed: _next,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: data.accent,
                          foregroundColor: Colors.black,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                          textStyle: GoogleFonts.syne(
                              fontWeight: FontWeight.w800, fontSize: 14),
                        ),
                        child:
                            Text(_page == 2 ? 'Get Started' : 'Next'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingPage extends StatelessWidget {
  const _OnboardingPage({required this.data, required this.p});
  final _PageData data;
  final AppPalette p;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Illustration
            Container(
              width: 180, height: 180,
              decoration: BoxDecoration(
                color: data.accent.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: Center(child: data.icon),
            )
                .animate()
                .fadeIn(duration: 500.ms)
                .scale(begin: const Offset(0.85, 0.85), duration: 500.ms,
                    curve: Curves.easeOutBack),

            const SizedBox(height: 40),

            Text(data.headline,
                textAlign: TextAlign.center,
                style: GoogleFonts.syne(
                    fontSize: 26, fontWeight: FontWeight.w800,
                    color: p.text, height: 1.15))
                .animate()
                .fadeIn(delay: 150.ms, duration: 400.ms)
                .slideY(begin: 0.15),

            const SizedBox(height: 16),

            Text(data.body,
                textAlign: TextAlign.center,
                style: GoogleFonts.spaceGrotesk(
                    fontSize: 14, color: p.muted, height: 1.65))
                .animate()
                .fadeIn(delay: 250.ms, duration: 400.ms)
                .slideY(begin: 0.1),
          ],
        ),
      );
}

// ── Page metadata ─────────────────────────────────────────────
class _PageData {
  final Color accent;
  final Widget icon;
  final String headline;
  final String body;
  const _PageData({
    required this.accent,
    required this.icon,
    required this.headline,
    required this.body,
  });
}

// ── Drawn icons ───────────────────────────────────────────────

class _AdherenceIcon extends StatelessWidget {
  const _AdherenceIcon();
  @override
  Widget build(BuildContext context) => CustomPaint(
        size: const Size(90, 90),
        painter: _AdherencePainter(),
      );
}

class _AdherencePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    const green = AppColors.green;

    // Outer ring
    canvas.drawArc(
      Rect.fromCircle(center: Offset(cx, cy), radius: 36),
      -1.5708, 5.5, false,
      Paint()
        ..color = green.withValues(alpha: 0.25)
        ..strokeWidth = 6
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawArc(
      Rect.fromCircle(center: Offset(cx, cy), radius: 36),
      -1.5708, 5.5, false,
      Paint()
        ..color = green
        ..strokeWidth = 6
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );

    // Check mark
    final paint = Paint()
      ..color = green
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final path = Path()
      ..moveTo(cx - 14, cy)
      ..lineTo(cx - 4, cy + 12)
      ..lineTo(cx + 16, cy - 12);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_) => false;
}

class _ScheduleIcon extends StatelessWidget {
  const _ScheduleIcon();
  @override
  Widget build(BuildContext context) => CustomPaint(
        size: const Size(90, 90),
        painter: _SchedulePainter(),
      );
}

class _SchedulePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    const blue = AppColors.blue;
    final fillPaint = Paint()
      ..color = blue.withValues(alpha: 0.15)
      ..style = PaintingStyle.fill;
    final borderPaint = Paint()
      ..color = blue
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final dotPaint = Paint()
      ..color = blue
      ..style = PaintingStyle.fill;

    // Calendar card
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, cy + 4), width: 56, height: 52),
      const Radius.circular(8),
    );
    canvas.drawRRect(rect, fillPaint);
    canvas.drawRRect(rect, borderPaint);

    // Header band
    final header = RRect.fromRectAndCorners(
      Rect.fromLTWH(cx - 28, cy - 22, 56, 16),
      topLeft: const Radius.circular(8),
      topRight: const Radius.circular(8),
    );
    canvas.drawRRect(header, Paint()..color = blue);

    // Dot grid
    for (var row = 0; row < 2; row++) {
      for (var col = 0; col < 3; col++) {
        final dx = cx - 14 + col * 14.0;
        final dy = cy + 6 + row * 14.0;
        canvas.drawCircle(Offset(dx, dy), 3, dotPaint);
      }
    }

    // Highlight first dot in green
    canvas.drawCircle(Offset(cx - 14, cy + 6), 3,
        Paint()..color = AppColors.green);
  }

  @override
  bool shouldRepaint(_) => false;
}

class _AnalyticsIcon extends StatelessWidget {
  const _AnalyticsIcon();
  @override
  Widget build(BuildContext context) => CustomPaint(
        size: const Size(90, 90),
        painter: _AnalyticsPainter(),
      );
}

class _AnalyticsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    const purple = AppColors.purple;

    final bars = [
      (0.5, AppColors.green),
      (0.85, purple),
      (0.6, AppColors.blue),
      (1.0, purple),
    ];

    const barW = 10.0;
    const gap = 6.0;
    final totalW = bars.length * barW + (bars.length - 1) * gap;
    var x = cx - totalW / 2;
    const baseY = 38.0;
    const maxH = 44.0;

    for (final (pct, color) in bars) {
      final h = maxH * pct;
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, cy + baseY - h, barW, h),
        const Radius.circular(3),
      );
      canvas.drawRRect(
          rect,
          Paint()
            ..color = color.withValues(alpha: 0.2)
            ..style = PaintingStyle.fill);
      canvas.drawRRect(
          rect,
          Paint()
            ..color = color
            ..style = PaintingStyle.fill
            ..shader = LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [color, color.withValues(alpha: 0.7)],
            ).createShader(Rect.fromLTWH(x, cy + baseY - h, barW, h)));
      x += barW + gap;
    }

    // Base line
    canvas.drawLine(
      Offset(cx - totalW / 2 - 4, cy + baseY),
      Offset(cx + totalW / 2 + 4, cy + baseY),
      Paint()
        ..color = purple.withValues(alpha: 0.4)
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_) => false;
}
