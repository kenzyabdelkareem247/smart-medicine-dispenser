# Feature Definitions — Adherence Risk Classifier

All features are computed **per patient over a 30-day rolling window** from two
sources:

| Source | Firebase path | Key fields |
|---|---|---|
| Dose events | `/dispensers/{id}/events` | `event`, `dose_label`, `notes`, `timestamp` |
| Schedule | `/dispensers/{id}/schedule` | `label`, `time`, `priority` |

The join key between the two sources is **`dose_label` ↔ `schedule.label`**
(case-insensitive exact match). This is how each event inherits its dose's priority.

> **Window**: `now - 30 days ≤ timestamp < now`.  
> Patients with fewer than 3 scheduled doses in the window are excluded (insufficient data).

---

## Feature table

| # | Name | Type | Range | Description |
|---|---|---|---|---|
| 1 | `adherence_rate` | float | [0, 1] | Fraction of scheduled doses actually taken |
| 2 | `missed_count` | int | ≥ 0 | Raw count of DOSE_MISSED events |
| 3 | `on_time_rate` | float | [0, 1] | Fraction of taken doses that were on time |
| 4 | `skipped_count` | int | ≥ 0 | Raw count of DOSE_SKIPPED events |
| 5 | `priority_weighted_miss_score` | float | ≥ 0 | Weighted sum of missed/skipped doses by priority |
| 6 | `timing_consistency` | float | ≥ 0 | Variance of per-dose delay (minutes); lower = more consistent |
| 7 | `recent_trend` | float | [-1, 1] | Adherence change: last 7 days minus prior 23 days |

---

## Detailed formulas

### 1. `adherence_rate`

```
doses_scheduled  = count of schedule slots × (30 / 1)   # slots active in window
doses_taken      = count of DOSE_TAKEN events in window

adherence_rate   = doses_taken / doses_scheduled
```

Clipped to [0, 1]. Matches the clinical convention (Osterberg & Blaschke, NEJM 2005)
that defines non-adherence as < 80% of doses taken.

---

### 2. `missed_count`

```
missed_count = count of events where event == 'DOSE_MISSED'
```

Raw integer count, not normalised. Kept raw so the model can weight severity
differently from the rate.

---

### 3. `on_time_rate`

```
on_time_events = count of DOSE_TAKEN events where notes == 'on_time'
taken_events   = count of DOSE_TAKEN events

on_time_rate   = on_time_events / taken_events   (0.0 if taken_events == 0)
```

A patient who takes every dose but always late will have `adherence_rate = 1.0`
but `on_time_rate < 1.0`, allowing the model to distinguish punctuality from
bare compliance.

---

### 4. `skipped_count`

```
skipped_count = count of events where event == 'DOSE_SKIPPED'
```

Skipped doses are patient-initiated (the device was dismissed). They differ
behaviourally from misses (where the device got no response) and are kept as a
separate feature.

---

### 5. `priority_weighted_miss_score` ⭐ Headline feature

This is the most decision-relevant feature. It penalises misses and skips
proportionally to the medical importance of the dose.

**Priority weights** (from `DosePriority` in the Flutter app):

| Priority | Weight |
|---|---|
| `high` | 3 |
| `medium` | 2 |
| `low` | 1 |

**Join procedure:**

```
For each event e where event ∈ {'DOSE_MISSED', 'DOSE_SKIPPED'}:
    match = schedule entry where label == e.dose_label  (case-insensitive)
    weight = priority_weight[match.priority]  (default: 2 if no match)
    score += weight

priority_weighted_miss_score = sum of weights over all missed/skipped events
```

**Why this matters for the defence:**  
Two patients can have the same `missed_count = 3`, but if one missed three
low-priority doses (score = 3) and the other missed three high-priority doses
(score = 9), only the second is clinically alarming. This feature encodes that
distinction directly and is expected to rank as one of the top feature importances
in Phase 5.

**Normalised variant** (also computed for comparison):

```
priority_weighted_miss_score_norm = priority_weighted_miss_score
                                    / (doses_scheduled × 3)
```

The raw (unnormalised) version is used as the primary feature; the normalised
version is included in the dataset as a reference column.

---

### 6. `timing_consistency`

```
delays = [delay_minutes(e) for e in DOSE_TAKEN events]
       where delay_minutes = 0 if notes == 'on_time'
                           = int parsed from 'late_{N}min' otherwise

timing_consistency = variance(delays)   (0.0 if fewer than 2 taken doses)
```

High variance means the patient's timing is erratic even when they do take doses.
Combined with `on_time_rate`, this catches patients who are inconsistent rather
than reliably late.

Units: minutes². Not normalised — the Random Forest handles scale internally.

---

### 7. `recent_trend`

```
last_7d_rate  = adherence_rate computed over [now-7d, now)
prior_23d_rate = adherence_rate computed over [now-30d, now-7d)

recent_trend  = last_7d_rate - prior_23d_rate
```

Range: [-1, 1].

| Value | Interpretation |
|---|---|
| > +0.1 | Improving — patient is getting better |
| -0.1 to +0.1 | Stable |
| < -0.1 | Declining — early warning signal |

A patient with good historical adherence but a sharp recent decline should still
be flagged. This feature allows the model to catch that pattern even when the
30-day overall rate looks acceptable.

---

## Feature interaction notes

The features are deliberately **not orthogonal** — `missed_count` and
`adherence_rate` are correlated by construction. This is intentional: Random
Forests handle correlated features well (via feature sub-sampling at each split),
and keeping both allows the model to use whichever is most discriminative at each
node. If dimensionality becomes a concern, `missed_count` and `skipped_count`
can be dropped in favour of the rate features without significant loss.

---

## Labelling rule (for mock data generator)

Labels are assigned deterministically from features, then noise is injected:

```
if adherence_rate >= 0.85
   and priority_weighted_miss_score <= 4
   and recent_trend >= -0.1:
    label = 'good'

elif adherence_rate >= 0.65
   or (priority_weighted_miss_score <= 10
       and recent_trend >= -0.2):
    label = 'needs_attention'

else:
    label = 'at_risk'
```

These thresholds are synthetic conventions, not clinical standards.

---

## Non-features (explicitly excluded)

| Excluded | Reason |
|---|---|
| Patient age / demographics | Not collected by the device |
| Medication name / type | Device is medication-agnostic |
| Real-time dose content | Hardware sensor not in current scope |
| Identity / Firebase UID | Not predictive; privacy boundary |
