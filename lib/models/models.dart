// lib/models/models.dart

enum DosePriority { high, medium, low }

extension DosePriorityExt on DosePriority {
  String get value => name;
  String get label => '${name[0].toUpperCase()}${name.substring(1)}';
  int get level => switch (this) {
    DosePriority.high   => 3,
    DosePriority.medium => 2,
    DosePriority.low    => 1,
  };
  static DosePriority fromValue(String? v) {
    if (v == null) return DosePriority.medium;
    return DosePriority.values.firstWhere(
      (e) => e.name == v.toLowerCase(),
      orElse: () => DosePriority.medium,
    );
  }
}

class DoseEvent {
  final String key;
  final String event;
  final String notes;
  final String datetime;
  final int timestamp;
  final String doseLabel;

  DoseEvent({
    required this.key,
    required this.event,
    this.notes = '',
    this.datetime = '',
    this.timestamp = 0,
    this.doseLabel = '',
  });

  factory DoseEvent.fromMap(String key, Map<dynamic, dynamic> m) => DoseEvent(
        key: key,
        event: m['event'] ?? '',
        notes: m['notes'] ?? '',
        datetime: m['datetime'] ?? '',
        timestamp: m['timestamp'] ?? 0,
        doseLabel: m['dose_label'] ?? '',
      );

  // Parse delay from notes field: "on_time" | "late_7min"
  int? get delayMinutes {
    if (notes == 'on_time') return 0;
    final match = RegExp(r'late_(\d+)min').firstMatch(notes);
    return match != null ? int.parse(match.group(1)!) : null;
  }

  bool get isLate => notes.startsWith('late_');
  bool get isOnTime => notes == 'on_time';

  String get delayLabel {
    if (isOnTime) return 'On time';
    final d = delayMinutes;
    if (d != null) return '+$d min late';
    if (isLate) return 'Late';
    return '';
  }
}

class DoseSlot {
  final String key;
  final String time; // HH:MM 24h
  final String label;
  final DosePriority priority;

  DoseSlot({
    required this.key,
    required this.time,
    required this.label,
    this.priority = DosePriority.medium,
  });

  factory DoseSlot.fromMap(String key, Map<dynamic, dynamic> m) => DoseSlot(
        key: key,
        time: m['time'] ?? '00:00',
        label: m['label'] ?? 'Dose',
        priority: DosePriorityExt.fromValue(m['priority']),
      );

  String get time12h {
    final parts = time.split(':');
    final h = int.parse(parts[0]);
    final m = parts[1];
    final ampm = h < 12 ? 'AM' : 'PM';
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:$m $ampm';
  }
}

class DeviceStatus {
  final String event;
  final String notes;
  final String datetime;

  DeviceStatus({this.event = '', this.notes = '', this.datetime = ''});

  factory DeviceStatus.fromMap(Map<dynamic, dynamic> m) => DeviceStatus(
        event: m['event'] ?? '',
        notes: m['notes'] ?? '',
        datetime: m['datetime'] ?? '',
      );
}

class DoseCounter {
  final int remaining;
  DoseCounter({required this.remaining});
  factory DoseCounter.fromMap(Map<dynamic, dynamic> m) =>
      DoseCounter(remaining: m['remaining'] ?? -1);
}

class AdherenceStatus {
  final String label;
  final double confidence;
  final double score;
  final List<String> topFactors;
  final String updatedAt;
  final String source;

  const AdherenceStatus({
    required this.label,
    required this.confidence,
    required this.score,
    required this.topFactors,
    required this.updatedAt,
    required this.source,
  });

  factory AdherenceStatus.fromMap(Map<dynamic, dynamic> m) => AdherenceStatus(
        label:      m['label'] as String? ?? 'unknown',
        confidence: (m['confidence'] as num?)?.toDouble() ?? 0.0,
        score:      (m['score'] as num?)?.toDouble() ?? 0.0,
        topFactors: (m['top_factors'] as List?)
                        ?.map((e) => e.toString())
                        .toList() ??
                    [],
        updatedAt:  m['updated_at'] as String? ?? '',
        source:     m['source'] as String? ?? '',
      );

  String get displayLabel => switch (label) {
        'good'            => 'Good',
        'needs_attention' => 'Needs Attention',
        'at_risk'         => 'At Risk',
        _                 => label,
      };
}

class Analytics {
  final int taken;
  final int missed;
  final int skipped;
  final int emergency;
  final int onTime;
  final int lateCount;
  final double avgDelay;
  final int bestStreak;
  final String worstDose;
  final int total;

  Analytics({
    this.taken = 0,
    this.missed = 0,
    this.skipped = 0,
    this.emergency = 0,
    this.onTime = 0,
    this.lateCount = 0,
    this.avgDelay = 0,
    this.bestStreak = 0,
    this.worstDose = '—',
    this.total = 0,
  });

  int get adherencePct =>
      (taken + missed) > 0 ? ((taken / (taken + missed)) * 100).round() : 0;
  int get punctualityPct =>
      taken > 0 ? ((onTime / taken) * 100).round() : 0;

  String get verdict {
    if (total < 3) return 'Not enough data yet.';
    if (adherencePct >= 90 && punctualityPct >= 80) {
      return '✅ Excellent adherence ($adherencePct%). On time $punctualityPct% of doses.';
    } else if (adherencePct >= 75) {
      return '⚠️ Good adherence ($adherencePct%) but punctuality could improve ($punctualityPct% on time).';
    } else if (missed > taken) {
      return '🔴 Poor adherence — $missed missed vs $taken taken. Attention needed.';
    } else if (skipped > total * 0.3) {
      return '⚠️ High skip rate. Consider reviewing the schedule.';
    } else {
      return '📈 Adherence: $adherencePct% | On-time: $punctualityPct% | Streak: $bestStreak doses.';
    }
  }

  factory Analytics.compute(List<DoseEvent> events) {
    final doses = events.where((e) =>
        ['DOSE_TAKEN', 'DOSE_MISSED', 'DOSE_SKIPPED'].contains(e.event)).toList();
    final taken = doses.where((e) => e.event == 'DOSE_TAKEN').length;
    final missed = doses.where((e) => e.event == 'DOSE_MISSED').length;
    final skipped = doses.where((e) => e.event == 'DOSE_SKIPPED').length;
    final emergency = events.where((e) => e.event == 'EMERGENCY').length;
    final onTime = doses.where((e) => e.event == 'DOSE_TAKEN' && e.isOnTime).length;
    final lateRows = doses.where((e) => e.event == 'DOSE_TAKEN' && e.isLate).toList();
    final delays = lateRows.map((e) => e.delayMinutes).whereType<int>().toList();
    final avgDelay = delays.isNotEmpty
        ? delays.reduce((a, b) => a + b) / delays.length
        : 0.0;

    int streak = 0, maxStreak = 0, cur = 0;
    for (final d in doses) {
      if (d.event == 'DOSE_TAKEN') { cur++; maxStreak = cur > maxStreak ? cur : maxStreak; }
      else cur = 0;
    }

    final badByLabel = <String, int>{};
    for (final d in doses) {
      if (d.event != 'DOSE_TAKEN') {
        final lbl = d.doseLabel.isEmpty ? 'Unknown' : d.doseLabel;
        badByLabel[lbl] = (badByLabel[lbl] ?? 0) + 1;
      }
    }
    final worstDose = badByLabel.isEmpty
        ? '—'
        : badByLabel.entries.reduce((a, b) => a.value > b.value ? a : b).key;

    return Analytics(
      taken: taken, missed: missed, skipped: skipped, emergency: emergency,
      onTime: onTime, lateCount: lateRows.length, avgDelay: avgDelay,
      bestStreak: maxStreak, worstDose: worstDose, total: doses.length,
    );
  }
}
