"""
generate_mock_data.py
Synthetic patient dataset for the CareHub adherence-risk classifier.

All data is SYNTHETIC. No real patient data was used.

Clinical reference:
    Osterberg & Blaschke (NEJM 2005) define non-adherence as taking fewer than
    80% of prescribed doses over a measurement window. We use 0.80 as the primary
    adherence boundary, with 0.65 as the at-risk floor.

Output:
    mock_patients.csv — one row per patient, features + label.
"""

import numpy as np
import pandas as pd

# ── Reproducibility ────────────────────────────────────────────────────────────
SEED = 42
rng = np.random.default_rng(SEED)

# ── Dataset size & class imbalance ────────────────────────────────────────────
# Reflects realistic population distribution:
#   most patients are broadly adherent ("good"),
#   a meaningful minority needs attention,
#   a smaller high-concern group is at risk.
# Source of imbalance ratios: mirrors chronic-disease adherence literature
# where ~50-60% of patients are broadly adherent long-term.
N_GOOD            = 420   # ~52%
N_NEEDS_ATTENTION = 240   # ~30%
N_AT_RISK         = 140   # ~18%
N_TOTAL           = N_GOOD + N_NEEDS_ATTENTION + N_AT_RISK  # 800


# ── Helper: clip and add gaussian noise ───────────────────────────────────────
def noisy(arr, sigma, lo=None, hi=None):
    out = arr + rng.normal(0, sigma, size=len(arr))
    if lo is not None:
        out = np.clip(out, lo, hi)
    return out


# ══════════════════════════════════════════════════════════════════════════════
# SECTION 1 — Generate per-class feature profiles
# ══════════════════════════════════════════════════════════════════════════════

def generate_good(n):
    """
    High adherence, mostly on time, few misses, low priority-weighted score,
    stable or improving recent trend.
    """
    adherence_rate    = noisy(rng.uniform(0.85, 1.00, n),  sigma=0.03, lo=0.0, hi=1.0)
    missed_count      = rng.integers(0, 4, n).astype(float)
    on_time_rate      = noisy(rng.uniform(0.75, 1.00, n),  sigma=0.05, lo=0.0, hi=1.0)
    skipped_count     = rng.integers(0, 3, n).astype(float)
    # Mostly low-priority misses → score stays small
    pwms              = missed_count * rng.uniform(1.0, 2.0, n) + \
                        skipped_count * rng.uniform(0.5, 1.5, n)
    pwms              = noisy(pwms, sigma=1.0, lo=0.0)
    timing_consistency = noisy(rng.uniform(0, 25, n), sigma=5, lo=0.0)
    recent_trend      = noisy(rng.uniform(-0.05, 0.18, n), sigma=0.04, lo=-1.0, hi=1.0)
    return _frame(n, adherence_rate, missed_count, on_time_rate, skipped_count,
                  pwms, timing_consistency, recent_trend, 'good')


def generate_needs_attention(n):
    """
    Moderate adherence, declining punctuality, moderate miss score,
    mildly negative trend. Overlaps with 'good' at the boundary intentionally.
    """
    adherence_rate    = noisy(rng.uniform(0.63, 0.87, n),  sigma=0.05, lo=0.0, hi=1.0)
    missed_count      = rng.integers(3, 10, n).astype(float)
    on_time_rate      = noisy(rng.uniform(0.45, 0.80, n),  sigma=0.07, lo=0.0, hi=1.0)
    skipped_count     = rng.integers(2, 8, n).astype(float)
    # Mix of low and medium priority misses
    pwms              = missed_count * rng.uniform(1.5, 2.5, n) + \
                        skipped_count * rng.uniform(1.0, 2.0, n)
    pwms              = noisy(pwms, sigma=2.5, lo=0.0)
    timing_consistency = noisy(rng.uniform(20, 100, n), sigma=15, lo=0.0)
    recent_trend      = noisy(rng.uniform(-0.22, 0.06, n), sigma=0.05, lo=-1.0, hi=1.0)
    return _frame(n, adherence_rate, missed_count, on_time_rate, skipped_count,
                  pwms, timing_consistency, recent_trend, 'needs_attention')


def generate_at_risk(n):
    """
    Low adherence, frequent high-priority misses, sharp negative trend.
    Includes patients with emergency events reflected in skipped_count spike.
    """
    adherence_rate    = noisy(rng.uniform(0.25, 0.65, n),  sigma=0.06, lo=0.0, hi=1.0)
    missed_count      = rng.integers(8, 22, n).astype(float)
    on_time_rate      = noisy(rng.uniform(0.10, 0.50, n),  sigma=0.08, lo=0.0, hi=1.0)
    skipped_count     = rng.integers(5, 16, n).astype(float)
    # Predominantly high-priority misses → weight skews toward 3
    pwms              = missed_count * rng.uniform(2.0, 3.0, n) + \
                        skipped_count * rng.uniform(1.5, 2.5, n)
    pwms              = noisy(pwms, sigma=4.0, lo=0.0)
    timing_consistency = noisy(rng.uniform(80, 300, n),  sigma=30, lo=0.0)
    recent_trend      = noisy(rng.uniform(-0.45, -0.08, n), sigma=0.06, lo=-1.0, hi=1.0)
    return _frame(n, adherence_rate, missed_count, on_time_rate, skipped_count,
                  pwms, timing_consistency, recent_trend, 'at_risk')


def _frame(n, adherence_rate, missed_count, on_time_rate, skipped_count,
           pwms, timing_consistency, recent_trend, label):
    return pd.DataFrame({
        'adherence_rate':               np.round(adherence_rate,    4),
        'missed_count':                 np.round(missed_count,       1),
        'on_time_rate':                 np.round(on_time_rate,       4),
        'skipped_count':                np.round(skipped_count,      1),
        'priority_weighted_miss_score': np.round(pwms,               2),
        'timing_consistency':           np.round(timing_consistency, 2),
        'recent_trend':                 np.round(recent_trend,       4),
        'label':                        label,
    })


# ══════════════════════════════════════════════════════════════════════════════
# SECTION 2 — Inject edge cases
# Edge cases that would trip up a naive threshold model.
# ══════════════════════════════════════════════════════════════════════════════

def generate_edge_cases():
    rows = []

    # EC-1: Perfect adherence but worsening trend (early warning)
    # Overall rate looks fine, but the last 7 days are sharply down.
    # Should be labelled 'needs_attention', not 'good'.
    for _ in range(18):
        rows.append({
            'adherence_rate':               rng.uniform(0.82, 0.92),
            'missed_count':                 rng.integers(1, 4),
            'on_time_rate':                 rng.uniform(0.70, 0.90),
            'skipped_count':                rng.integers(0, 3),
            'priority_weighted_miss_score': rng.uniform(2, 8),
            'timing_consistency':           rng.uniform(5, 30),
            'recent_trend':                 rng.uniform(-0.40, -0.25),
            'label':                        'needs_attention',
        })

    # EC-2: Low adherence rate but stable trend (chronic stable non-adherer)
    # Not worsening — consistent pattern the caregiver already knows about.
    # Still at_risk because absolute adherence is low.
    for _ in range(15):
        rows.append({
            'adherence_rate':               rng.uniform(0.40, 0.62),
            'missed_count':                 rng.integers(7, 14),
            'on_time_rate':                 rng.uniform(0.30, 0.60),
            'skipped_count':                rng.integers(4, 10),
            'priority_weighted_miss_score': rng.uniform(18, 35),
            'timing_consistency':           rng.uniform(10, 50),
            'recent_trend':                 rng.uniform(-0.05, 0.05),
            'label':                        'at_risk',
        })

    # EC-3: Good overall, but very high timing variance (erratic even when compliant)
    # Catches patients who take doses at wildly inconsistent times.
    for _ in range(14):
        rows.append({
            'adherence_rate':               rng.uniform(0.83, 0.95),
            'missed_count':                 rng.integers(0, 3),
            'on_time_rate':                 rng.uniform(0.20, 0.45),
            'skipped_count':                rng.integers(0, 2),
            'priority_weighted_miss_score': rng.uniform(0, 6),
            'timing_consistency':           rng.uniform(150, 350),
            'recent_trend':                 rng.uniform(-0.08, 0.08),
            'label':                        'needs_attention',
        })

    # EC-4: Mostly good, but missed several HIGH-priority doses
    # Low missed_count but high priority_weighted_miss_score.
    for _ in range(16):
        rows.append({
            'adherence_rate':               rng.uniform(0.75, 0.88),
            'missed_count':                 rng.integers(2, 5),
            'on_time_rate':                 rng.uniform(0.65, 0.85),
            'skipped_count':                rng.integers(1, 4),
            'priority_weighted_miss_score': rng.uniform(16, 28),  # all high-weight
            'timing_consistency':           rng.uniform(10, 40),
            'recent_trend':                 rng.uniform(-0.15, 0.05),
            'label':                        'needs_attention',
        })

    # EC-5: Very poor adherence but dramatically improving trend
    # System caught the problem; patient is recovering.
    # Could argue 'at_risk' or 'needs_attention' — we label 'needs_attention'
    # to reflect the recovery signal, but still flag for caregiver awareness.
    for _ in range(12):
        rows.append({
            'adherence_rate':               rng.uniform(0.42, 0.65),
            'missed_count':                 rng.integers(6, 12),
            'on_time_rate':                 rng.uniform(0.25, 0.55),
            'skipped_count':                rng.integers(3, 8),
            'priority_weighted_miss_score': rng.uniform(14, 28),
            'timing_consistency':           rng.uniform(40, 120),
            'recent_trend':                 rng.uniform(0.18, 0.38),
            'label':                        'needs_attention',
        })

    # EC-6: Near-zero adherence (hospitalized / device off)
    # Extreme at_risk — important that recall covers these.
    for _ in range(10):
        rows.append({
            'adherence_rate':               rng.uniform(0.0, 0.25),
            'missed_count':                 rng.integers(18, 30),
            'on_time_rate':                 rng.uniform(0.0, 0.20),
            'skipped_count':                rng.integers(10, 20),
            'priority_weighted_miss_score': rng.uniform(45, 90),
            'timing_consistency':           rng.uniform(0, 15),  # no data = low variance
            'recent_trend':                 rng.uniform(-0.30, 0.10),
            'label':                        'at_risk',
        })

    df = pd.DataFrame(rows)
    for col in ['adherence_rate', 'on_time_rate', 'recent_trend']:
        df[col] = df[col].clip(-1.0, 1.0)
    return df.round({
        'adherence_rate': 4, 'missed_count': 1, 'on_time_rate': 4,
        'skipped_count': 1, 'priority_weighted_miss_score': 2,
        'timing_consistency': 2, 'recent_trend': 4,
    })


# ══════════════════════════════════════════════════════════════════════════════
# SECTION 3 — Label noise
# Flip ~4% of labels to simulate real-world mislabelling and ambiguity.
# Only flips to an ADJACENT class (good↔needs_attention, needs↔at_risk)
# to keep noise realistic rather than random.
# ══════════════════════════════════════════════════════════════════════════════

ADJACENT = {
    'good':             'needs_attention',
    'needs_attention':  'at_risk',       # flip direction chosen randomly below
    'at_risk':          'needs_attention',
}

def inject_label_noise(df, flip_rate=0.04):
    df = df.copy()
    n_flip = int(len(df) * flip_rate)
    flip_idx = rng.choice(df.index, size=n_flip, replace=False)
    for i in flip_idx:
        original = df.at[i, 'label']
        if original == 'needs_attention':
            # flip up or down with equal probability
            df.at[i, 'label'] = rng.choice(['good', 'at_risk'])
        else:
            df.at[i, 'label'] = ADJACENT[original]
    return df


# ══════════════════════════════════════════════════════════════════════════════
# SECTION 4 — Assemble, shuffle, save
# ══════════════════════════════════════════════════════════════════════════════

def main():
    print("Generating synthetic patient data...")

    df_good  = generate_good(N_GOOD)
    df_na    = generate_needs_attention(N_NEEDS_ATTENTION)
    df_risk  = generate_at_risk(N_AT_RISK)
    df_edge  = generate_edge_cases()

    df = pd.concat([df_good, df_na, df_risk, df_edge], ignore_index=True)
    df = inject_label_noise(df)
    df = df.sample(frac=1, random_state=SEED).reset_index(drop=True)
    df.index.name = 'patient_id'

    out_path = 'mock_patients.csv'
    df.to_csv(out_path)

    # ── Summary ───────────────────────────────────────────────────────────────
    print(f"\nDataset saved to {out_path}")
    print(f"Total patients : {len(df)}")
    print(f"\nClass distribution:")
    vc = df['label'].value_counts()
    for label, count in vc.items():
        pct = count / len(df) * 100
        print(f"  {label:<20} {count:>4}  ({pct:.1f}%)")

    print(f"\nFeature summary:")
    print(df.drop(columns='label').describe().round(3).to_string())

    print(f"\nEdge cases: {len(df_edge)} rows injected")
    print(f"Label noise: ~4% of rows flipped to adjacent class")
    print("\nDone.")


if __name__ == '__main__':
    main()
