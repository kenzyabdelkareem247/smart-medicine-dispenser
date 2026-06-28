# Problem Definition — Adherence Risk Classification

## Context

The CareHub Smart Medicine Dispenser tracks whether a patient takes each scheduled
dose, on time or late, and records every event to Firebase. The classifier reads
computed features over a **30-day rolling window** and outputs a risk class to
help caregivers decide when to intervene.

This is **caregiver decision-support**, not a medical diagnosis.

---

## Output classes

| Class | Label string | Meaning | Suggested caregiver action |
|---|---|---|---|
| 0 | `good` | Patient is consistently taking doses on time, few misses | Routine monitoring; no immediate action needed |
| 1 | `needs_attention` | Adherence is declining or punctuality is poor | Schedule a check-in; review the dose schedule |
| 2 | `at_risk` | Frequent misses, especially high-priority doses; trend is worsening | Escalate: contact patient or doctor promptly |

### Class boundaries (30-day window)

These thresholds are informed by the clinical literature, which commonly defines
**non-adherence as taking fewer than 80% of prescribed doses** (Osterberg &
Blaschke, NEJM 2005). Exact boundaries are tuned on the synthetic dataset and
should be re-validated on real patient data before clinical use.

| Feature | `good` | `needs_attention` | `at_risk` |
|---|---|---|---|
| adherence_rate | ≥ 0.85 | 0.65 – 0.85 | < 0.65 |
| priority_weighted_miss_score | low | moderate | high |
| recent_trend | stable or improving | slight decline | clear decline |

---

## Why "at_risk" recall is the primary metric

In a **caregiver decision-support** setting:

- A **false negative** (missing an at-risk patient) can lead to a medication crisis
  that goes unnoticed until it becomes serious. This is the high-cost error.
- A **false positive** (flagging a good patient) leads to an unnecessary check-in —
  low cost, easily corrected by the caregiver.

Therefore we optimise for **high recall on the "at_risk" class**, accepting a
modest drop in precision. We report macro-averaged F1 as the overall headline
metric but always surface per-class recall in evaluation.

**Primary metric: recall("at_risk") ≥ 0.80**
**Secondary metric: macro F1 ≥ 0.70**

---

## What the classifier is NOT

- It does **not** run inside the Flutter app. The app only reads the result from
  Firebase and displays it as a read-only status card.
- It is **not** a real-time system. It runs as a batch job (or via the Streamlit
  demo) and pushes a result to Firebase on demand.
- It is **not** clinically validated. All training data is synthetic. The tool
  must not be used for actual medical decisions without independent clinical validation.
- It does **not** predict individual dose events — it classifies a patient's
  adherence pattern over a window.

---

## Data note

All data used in this project is **synthetically generated**. No real patient data
was collected or used. Labels and outputs are clearly marked as synthetic throughout
the codebase and the Streamlit interface.
