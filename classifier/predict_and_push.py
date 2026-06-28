"""
predict_and_push.py
Standalone inference + Firebase push script for the CareHub adherence-risk classifier.

ARCHITECTURE ROLE
-----------------
This script is the batch-job component of the system. It runs independently
of the Streamlit demo and the Flutter app:

    [Firebase RT DB]  -->  predict_and_push.py  -->  [Firebase RT DB]
    (events/schedule)      (feature engineering        (adherence_status)
                            + RF prediction)

The Flutter app reads /adherence_status and displays it as a read-only card.
The Streamlit interface is a separate offline demo; it never calls Firebase.

SCHEDULING
----------
Run manually:
    python predict_and_push.py
    python predict_and_push.py --mock good       # push mock good patient
    python predict_and_push.py --mock at_risk    # push mock at-risk patient

Run automatically — pick one approach:
  Linux/macOS cron (every hour):
    0 * * * * /path/to/venv/bin/python /path/to/predict_and_push.py >> /var/log/carehub.log 2>&1

  Windows Task Scheduler:
    Action:  C:\\path\\to\\venv\\Scripts\\python.exe
    Arguments: C:\\path\\to\\predict_and_push.py
    Trigger: Daily / Hourly / On schedule

  GitHub Actions / any CI (add to workflow YAML):
    - run: python classifier/predict_and_push.py --mock at_risk

CREDENTIALS
-----------
Never hardcode secrets. Copy .env.example to .env and fill in:
    FIREBASE_HOST=your-project-default-rtdb.firebaseio.com
    FIREBASE_SECRET=your-database-secret
"""

import argparse
import json
import os
import sys
from datetime import datetime, timezone
from pathlib import Path

import joblib
import numpy as np
import pandas as pd
import requests
from dotenv import load_dotenv

# ── Load .env ─────────────────────────────────────────────────────────────────
load_dotenv(Path(__file__).parent / ".env")

FIREBASE_HOST   = os.getenv("FIREBASE_HOST", "")
FIREBASE_SECRET = os.getenv("FIREBASE_SECRET", "")

# Firebase REST base URL and target path
def _db_url(path: str) -> str:
    return f"https://{FIREBASE_HOST}{path}.json?auth={FIREBASE_SECRET}"

DISPENSER_ID   = "dispenser_001"
STATUS_PATH    = f"/dispensers/{DISPENSER_ID}/adherence_status"
EVENTS_PATH    = f"/dispensers/{DISPENSER_ID}/events"
SCHEDULE_PATH  = f"/dispensers/{DISPENSER_ID}/schedule"
WINDOW_DAYS    = 30

# ── Feature columns (must match training order) ────────────────────────────────
FEATURE_COLS = [
    "adherence_rate",
    "missed_count",
    "on_time_rate",
    "skipped_count",
    "priority_weighted_miss_score",
    "timing_consistency",
    "recent_trend",
]

LABEL_INV = {0: "good", 1: "needs_attention", 2: "at_risk"}

# ── Priority weights (mirrors DosePriority in the Flutter app) ─────────────────
PRIORITY_WEIGHT = {"high": 3, "medium": 2, "low": 1}


# ══════════════════════════════════════════════════════════════════════════════
# SECTION 1 — Firebase REST helpers
# ══════════════════════════════════════════════════════════════════════════════

def _get(path: str) -> dict | None:
    try:
        r = requests.get(_db_url(path), timeout=10)
        if r.status_code == 200 and r.text.strip() != "null":
            return r.json()
    except Exception as e:
        print(f"[WARN] GET {path} failed: {e}")
    return None


def _put(path: str, data: dict) -> bool:
    try:
        r = requests.put(
            _db_url(path),
            headers={"Content-Type": "application/json"},
            data=json.dumps(data),
            timeout=10,
        )
        return r.status_code in (200, 201)
    except Exception as e:
        print(f"[ERROR] PUT {path} failed: {e}")
        return False


# ══════════════════════════════════════════════════════════════════════════════
# SECTION 2 — Feature engineering from Firebase data
# Mirrors the formulas in FEATURES.md exactly.
# ══════════════════════════════════════════════════════════════════════════════

def fetch_and_compute(dispenser_id: str = DISPENSER_ID) -> dict | None:
    """
    Fetch events + schedule from Firebase and compute the 7 features
    defined in FEATURES.md over a 30-day rolling window.

    Returns a feature dict, or None if there is insufficient data.
    """
    events_raw   = _get(f"/dispensers/{dispenser_id}/events")
    schedule_raw = _get(f"/dispensers/{dispenser_id}/schedule")

    if not events_raw:
        print("[WARN] No events found in Firebase.")
        return None
    if not schedule_raw:
        print("[WARN] No schedule found in Firebase.")
        return None

    # -- Parse events ----------------------------------------------------------
    events = []
    now_ts  = datetime.now(timezone.utc).timestamp()
    cutoff  = now_ts - WINDOW_DAYS * 86400

    for key, val in events_raw.items():
        if not isinstance(val, dict):
            continue
        ts = val.get("timestamp", 0)
        if ts < cutoff:
            continue
        events.append({
            "event":      val.get("event", ""),
            "dose_label": val.get("dose_label", "").strip().lower(),
            "notes":      val.get("notes", ""),
            "timestamp":  ts,
        })

    if len(events) < 3:
        print("[WARN] Fewer than 3 events in the 30-day window — insufficient data.")
        return None

    df_events = pd.DataFrame(events)

    # -- Parse schedule (label -> priority lookup) -----------------------------
    priority_map: dict[str, str] = {}
    for key, val in schedule_raw.items():
        if isinstance(val, dict):
            label    = val.get("label", "").strip().lower()
            priority = val.get("priority", "medium").lower()
            priority_map[label] = priority

    # -- Derived event flags ---------------------------------------------------
    dose_event_types = {"DOSE_TAKEN", "DOSE_MISSED", "DOSE_SKIPPED"}
    df_dose = df_events[df_events["event"].isin(dose_event_types)].copy()

    taken   = df_dose[df_dose["event"] == "DOSE_TAKEN"]
    missed  = df_dose[df_dose["event"] == "DOSE_MISSED"]
    skipped = df_dose[df_dose["event"] == "DOSE_SKIPPED"]

    doses_scheduled = len(df_dose)
    if doses_scheduled == 0:
        print("[WARN] Zero dose events in window.")
        return None

    # 1. adherence_rate
    adherence_rate = float(np.clip(len(taken) / doses_scheduled, 0, 1))

    # 2. missed_count
    missed_count = float(len(missed))

    # 3. on_time_rate
    on_time_count = taken["notes"].eq("on_time").sum()
    on_time_rate  = float(on_time_count / len(taken)) if len(taken) > 0 else 0.0

    # 4. skipped_count
    skipped_count = float(len(skipped))

    # 5. priority_weighted_miss_score
    # Join each missed/skipped event to its schedule entry via dose_label
    pwms = 0.0
    for _, row in pd.concat([missed, skipped]).iterrows():
        label    = row["dose_label"]
        priority = priority_map.get(label, "medium")  # default medium if no match
        weight   = PRIORITY_WEIGHT.get(priority, 2)
        pwms    += weight
    priority_weighted_miss_score = pwms

    # 6. timing_consistency — variance of delay in minutes
    def _delay_minutes(notes: str) -> float | None:
        if notes == "on_time":
            return 0.0
        import re
        m = re.search(r"late_(\d+)min", notes)
        return float(m.group(1)) if m else None

    delays = [_delay_minutes(n) for n in taken["notes"] if _delay_minutes(n) is not None]
    timing_consistency = float(np.var(delays)) if len(delays) >= 2 else 0.0

    # 7. recent_trend — last 7d adherence minus prior 23d adherence
    cutoff_7d = now_ts - 7 * 86400
    recent_mask = df_dose["timestamp"] >= cutoff_7d
    prior_mask  = df_dose["timestamp"] < cutoff_7d

    recent_taken = (df_dose[recent_mask]["event"] == "DOSE_TAKEN").sum()
    recent_total = recent_mask.sum()
    prior_taken  = (df_dose[prior_mask]["event"] == "DOSE_TAKEN").sum()
    prior_total  = prior_mask.sum()

    last7_rate  = recent_taken / recent_total if recent_total > 0 else adherence_rate
    prior_rate  = prior_taken  / prior_total  if prior_total  > 0 else adherence_rate
    recent_trend = float(np.clip(last7_rate - prior_rate, -1.0, 1.0))

    return {
        "adherence_rate":               round(adherence_rate,               4),
        "missed_count":                 round(missed_count,                 1),
        "on_time_rate":                 round(on_time_rate,                 4),
        "skipped_count":                round(skipped_count,                1),
        "priority_weighted_miss_score": round(priority_weighted_miss_score, 2),
        "timing_consistency":           round(timing_consistency,           2),
        "recent_trend":                 round(recent_trend,                 4),
    }


# ══════════════════════════════════════════════════════════════════════════════
# SECTION 3 — Mock patient fallback
# ══════════════════════════════════════════════════════════════════════════════

MOCK_PATIENTS = {
    "good": {
        "adherence_rate":               0.95,
        "missed_count":                 1.0,
        "on_time_rate":                 0.88,
        "skipped_count":                0.0,
        "priority_weighted_miss_score": 2.0,
        "timing_consistency":           8.5,
        "recent_trend":                 0.04,
    },
    "needs_attention": {
        "adherence_rate":               0.73,
        "missed_count":                 6.0,
        "on_time_rate":                 0.58,
        "skipped_count":                4.0,
        "priority_weighted_miss_score": 13.5,
        "timing_consistency":           62.0,
        "recent_trend":                 -0.12,
    },
    "at_risk": {
        "adherence_rate":               0.42,
        "missed_count":                 14.0,
        "on_time_rate":                 0.22,
        "skipped_count":                9.0,
        "priority_weighted_miss_score": 38.0,
        "timing_consistency":           185.0,
        "recent_trend":                 -0.31,
    },
}


# ══════════════════════════════════════════════════════════════════════════════
# SECTION 4 — Predict
# ══════════════════════════════════════════════════════════════════════════════

def predict(model, features: dict) -> tuple[str, float, float, list[str]]:
    X      = pd.DataFrame([features])[FEATURE_COLS]
    proba  = model.predict_proba(X)[0]
    pred   = int(np.argmax(proba))
    label  = LABEL_INV[pred]
    conf   = float(proba[pred])
    score  = float((proba[1] * 1 + proba[2] * 2) / 2 * 100)

    # Plain-language top factors (mirrors app.py logic)
    factors = _top_factors(features, proba, model)
    return label, conf, score, factors


def _top_factors(features: dict, proba, model) -> list[str]:
    rf  = model.named_steps["clf"]
    imp = dict(zip(FEATURE_COLS, rf.feature_importances_))
    weighted: list[tuple[float, str]] = []

    pwms = features["priority_weighted_miss_score"]
    adh  = features["adherence_rate"]
    miss = features["missed_count"]
    skip = features["skipped_count"]
    otr  = features["on_time_rate"]
    tc   = features["timing_consistency"]
    rt   = features["recent_trend"]

    if pwms >= 30:
        weighted.append((imp["priority_weighted_miss_score"] * 3,
            f"Priority-weighted miss score {pwms:.1f} — multiple HIGH-priority doses missed"))
    elif pwms >= 15:
        weighted.append((imp["priority_weighted_miss_score"] * 2,
            f"Priority-weighted miss score {pwms:.1f} — medium/high-priority doses missed"))
    elif pwms >= 6:
        weighted.append((imp["priority_weighted_miss_score"] * 1,
            f"Priority-weighted miss score {pwms:.1f} — some low-priority doses missed"))

    if adh < 0.65:
        weighted.append((imp["adherence_rate"] * 3,
            f"Adherence {adh*100:.0f}% — well below the 80% threshold"))
    elif adh < 0.80:
        weighted.append((imp["adherence_rate"] * 2,
            f"Adherence {adh*100:.0f}% — below the 80% threshold"))

    if miss >= 12:
        weighted.append((imp["missed_count"] * 2.5,
            f"{int(miss)} doses missed in 30 days"))
    elif miss >= 6:
        weighted.append((imp["missed_count"] * 1.5,
            f"{int(miss)} doses missed in 30 days — moderate frequency"))

    if rt <= -0.25:
        weighted.append((imp["recent_trend"] * 3,
            f"Adherence dropped {abs(rt)*100:.0f}% in the last 7 days"))
    elif rt <= -0.10:
        weighted.append((imp["recent_trend"] * 1.8,
            f"Adherence declined {abs(rt)*100:.0f}% recently"))

    if otr < 0.40:
        weighted.append((imp["on_time_rate"] * 2,
            f"Only {otr*100:.0f}% of taken doses were on time"))
    elif otr < 0.65:
        weighted.append((imp["on_time_rate"] * 1.2,
            f"{otr*100:.0f}% of taken doses were on time — punctuality low"))

    if tc >= 150:
        weighted.append((imp["timing_consistency"] * 2,
            f"Timing variance {tc:.0f} min² — highly erratic dose timing"))
    elif tc >= 60:
        weighted.append((imp["timing_consistency"],
            f"Timing variance {tc:.0f} min² — inconsistent dose times"))

    if skip >= 10:
        weighted.append((imp["skipped_count"] * 2,
            f"{int(skip)} doses skipped (patient-dismissed)"))
    elif skip >= 5:
        weighted.append((imp["skipped_count"],
            f"{int(skip)} doses skipped"))

    if not weighted:
        return ["All indicators within expected range for a well-adherent patient"]

    weighted.sort(key=lambda x: -x[0])
    return [msg for _, msg in weighted[:4]]


# ══════════════════════════════════════════════════════════════════════════════
# SECTION 5 — Push result to Firebase
# ══════════════════════════════════════════════════════════════════════════════

def push_result(label: str, confidence: float, score: float,
                top_factors: list[str], features: dict,
                source_note: str = "synthetic_model") -> bool:

    payload = {
        "label":      label,
        "confidence": round(confidence, 4),
        "score":      round(score, 1),
        "top_factors": top_factors,
        "features_used": features,
        "updated_at": datetime.now(timezone.utc).isoformat(),
        "source":     source_note,
    }

    print(f"\nPushing to Firebase: {STATUS_PATH}")
    print(json.dumps(payload, indent=2))

    ok = _put(STATUS_PATH, payload)
    if ok:
        print(f"\n[OK] Result written to {STATUS_PATH}")
    else:
        print(f"\n[ERROR] Firebase PUT failed.")
    return ok


# ══════════════════════════════════════════════════════════════════════════════
# Main
# ══════════════════════════════════════════════════════════════════════════════

def main():
    parser = argparse.ArgumentParser(
        description="CareHub: compute adherence features and push risk prediction to Firebase.")
    parser.add_argument(
        "--mock", choices=["good", "needs_attention", "at_risk"],
        default=None,
        help="Use a mock patient instead of reading live Firebase data. "
             "Useful when real events are unavailable or for testing.")
    parser.add_argument(
        "--dry-run", action="store_true",
        help="Compute and print the result but do NOT write to Firebase.")
    args = parser.parse_args()

    # ── Validate credentials (unless mock + dry-run) ──────────────────────────
    if not args.dry_run or args.mock is None:
        if not FIREBASE_HOST or not FIREBASE_SECRET:
            print("[ERROR] FIREBASE_HOST and FIREBASE_SECRET must be set in .env")
            print("        Copy .env.example to .env and fill in your credentials.")
            sys.exit(1)

    # ── Load model ────────────────────────────────────────────────────────────
    model_path = Path(__file__).parent / "model.pkl"
    if not model_path.exists():
        print("[ERROR] model.pkl not found. Run train_model.py first.")
        sys.exit(1)
    model = joblib.load(model_path)
    print(f"Loaded model from {model_path}")

    # ── Compute features ──────────────────────────────────────────────────────
    if args.mock:
        features     = MOCK_PATIENTS[args.mock]
        source_note  = f"synthetic_model (mock:{args.mock})"
        print(f"Using mock patient: {args.mock}")
    else:
        print(f"Fetching data from Firebase ({DISPENSER_ID})...")
        features = fetch_and_compute(DISPENSER_ID)
        if features is None:
            print("[ERROR] Could not compute features from Firebase data.")
            print("        Re-run with --mock <class> to use synthetic data instead.")
            sys.exit(1)
        source_note = "synthetic_model"

    print("\nComputed features:")
    for k, v in features.items():
        print(f"  {k:<36} {v}")

    # ── Predict ───────────────────────────────────────────────────────────────
    label, confidence, score, top_factors = predict(model, features)

    print(f"\nPrediction:  {label}")
    print(f"Confidence:  {confidence*100:.1f}%")
    print(f"Risk score:  {score:.1f}/100")
    print(f"Top factors:")
    for f in top_factors:
        print(f"  * {f}")

    # ── Push (unless dry-run) ─────────────────────────────────────────────────
    if args.dry_run:
        print("\n[DRY RUN] Not writing to Firebase.")
        return

    ok = push_result(label, confidence, score, top_factors, features, source_note)
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
