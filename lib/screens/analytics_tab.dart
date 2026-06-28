// lib/screens/analytics_tab.dart
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/widgets.dart';

class AnalyticsTab extends StatelessWidget {
  final Analytics analytics;
  final List<DoseEvent> events;

  const AnalyticsTab({
    super.key,
    required this.analytics,
    required this.events,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const SectionHeader(title: '📊 BEHAVIOUR ANALYSIS'),

        // ── Stat cards ───────────────────────────────────────
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.5,
          children: [
            StatCard(
              label: 'PUNCTUALITY',
              value: '${analytics.punctualityPct}%',
              sub: 'taken on time',
              color: AppColors.green,
            ),
            StatCard(
              label: 'LATE DOSES',
              value: '${analytics.lateCount}',
              sub: 'taken but delayed',
              color: AppColors.orange,
            ),
            StatCard(
              label: 'AVG DELAY',
              value: analytics.lateCount > 0
                  ? '${analytics.avgDelay.round()} min'
                  : '—',
              sub: 'late doses only',
              color: AppColors.orange,
            ),
            StatCard(
              label: 'BEST STREAK',
              value: '${analytics.bestStreak}',
              sub: 'consecutive taken',
              color: AppColors.blue,
            ),
          ],
        ),

        const SizedBox(height: 12),

        StatCard(
          label: 'MOST MISSED',
          value: analytics.worstDose,
          sub: 'highest miss/skip rate',
          color: AppColors.red,
        ),

        const SizedBox(height: 20),

        // ── Pie chart ────────────────────────────────────────
        if (analytics.total > 0) ...[
          _PanelCard(
            title: 'DOSE OUTCOMES',
            child: SizedBox(
              height: 180,
              child: Row(children: [
                Expanded(
                  child: PieChart(
                    PieChartData(
                      sectionsSpace: 2,
                      centerSpaceRadius: 40,
                      sections: [
                        if (analytics.taken > 0)
                          _pie(analytics.taken, analytics.total,
                              AppColors.green, 'Taken'),
                        if (analytics.missed > 0)
                          _pie(analytics.missed, analytics.total,
                              AppColors.red, 'Missed'),
                        if (analytics.skipped > 0)
                          _pie(analytics.skipped, analytics.total,
                              AppColors.orange, 'Skipped'),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Legend(AppColors.green, 'Taken',   analytics.taken),
                    _Legend(AppColors.red,   'Missed',  analytics.missed),
                    _Legend(AppColors.orange,'Skipped', analytics.skipped),
                  ],
                ),
              ]),
            ),
          ).animate().fadeIn(delay: 200.ms),

          const SizedBox(height: 12),

          // ── Bar: distribution ─────────────────────────────
          _PanelCard(
            title: 'DISTRIBUTION',
            child: Column(children: [
              _BarRow('Taken',   analytics.taken,   analytics.total, AppColors.green),
              _BarRow('Missed',  analytics.missed,  analytics.total, AppColors.red),
              _BarRow('Skipped', analytics.skipped, analytics.total, AppColors.orange),
            ]),
          ).animate().fadeIn(delay: 300.ms),

          const SizedBox(height: 12),
        ],

        // ── Verdict ──────────────────────────────────────────
        _PanelCard(
          title: 'BEHAVIOUR SUMMARY',
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: p.surface2,
              borderRadius: BorderRadius.circular(8),
              border: Border(
                left: BorderSide(
                  color: analytics.adherencePct >= 85
                      ? AppColors.green
                      : analytics.adherencePct >= 70
                          ? AppColors.orange
                          : AppColors.red,
                  width: 3,
                ),
              ),
            ),
            child: Text(analytics.verdict,
                style: GoogleFonts.spaceGrotesk(
                    fontSize: 13, color: p.text, height: 1.6)),
          ),
        ).animate().fadeIn(delay: 400.ms),
      ],
    );
  }

  PieChartSectionData _pie(int val, int total, Color color, String title) {
    final pct = (val / total * 100).round();
    return PieChartSectionData(
      value: val.toDouble(),
      color: color,
      radius: 50,
      title: '$pct%',
      titleStyle: GoogleFonts.dmMono(
          fontSize: 11, color: Colors.black, fontWeight: FontWeight.w700),
    );
  }
}

class _PanelCard extends StatelessWidget {
  final String title;
  final Widget child;
  const _PanelCard({required this.title, required this.child});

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
          Text(title,
              style: GoogleFonts.dmMono(
                  fontSize: 10, color: p.muted,
                  letterSpacing: 0.8, fontWeight: FontWeight.w600)),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String label;
  final int count;
  const _Legend(this.color, this.label, this.count);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(children: [
          Container(
              width: 10, height: 10,
              decoration: BoxDecoration(
                  color: color, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 6),
          Text('$label ($count)',
              style: GoogleFonts.dmMono(
                  fontSize: 11, color: context.palette.text)),
        ]),
      );
}

class _BarRow extends StatelessWidget {
  final String label;
  final int value;
  final int total;
  final Color color;
  const _BarRow(this.label, this.value, this.total, this.color);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final pct = total > 0 ? value / total : 0.0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(children: [
        SizedBox(
          width: 56,
          child: Text(label,
              style: GoogleFonts.dmMono(fontSize: 11, color: p.muted)),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: pct,
              backgroundColor: p.border2,
              valueColor: AlwaysStoppedAnimation(color),
              minHeight: 6,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text('${(pct * 100).round()}%',
            style: GoogleFonts.dmMono(fontSize: 11, color: p.text)),
      ]),
    );
  }
}
