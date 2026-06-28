"""
app.py — CareHub Adherence Risk Classifier  |  Streamlit Demo Interface

PURPOSE: Standalone OFFLINE presentation / graduation-defence demo.
         Loads the trained Random Forest and lets the user build a hypothetical
         patient interactively to see live predictions.
         Does NOT call Firebase. Firebase push is handled by predict_and_push.py.

DATA NOTE: All data used to train this model is SYNTHETIC.
           No real patient data was collected or used.
           This tool is NOT for clinical use.
"""

import joblib
import numpy as np
import pandas as pd
import matplotlib.pyplot as plt
import matplotlib.patches as mpatches
import streamlit as st
from datetime import datetime, timezone
from pathlib import Path

# ── Page config (must be first Streamlit call) ────────────────────────────────
st.set_page_config(
    page_title="CareHub — Adherence Risk Demo",
    page_icon="💊",
    layout="wide",
    initial_sidebar_state="expanded",
)

# ── Constants ─────────────────────────────────────────────────────────────────
FEATURE_COLS = [
    "adherence_rate",
    "missed_count",
    "on_time_rate",
    "skipped_count",
    "priority_weighted_miss_score",
    "timing_consistency",
    "recent_trend",
]

FEATURE_LABELS = {
    "adherence_rate":               "Adherence Rate",
    "missed_count":                 "Missed Count",
    "on_time_rate":                 "On-Time Rate",
    "skipped_count":                "Skipped Count",
    "priority_weighted_miss_score": "Priority-Weighted Miss Score",
    "timing_consistency":           "Timing Consistency (variance, min²)",
    "recent_trend":                 "Recent Trend (last 7d vs prior 23d)",
}

FEATURE_HELP = {
    "adherence_rate":
        "Fraction of scheduled doses actually taken over 30 days (0 = none, 1 = all).",
    "missed_count":
        "Raw count of DOSE_MISSED events in the 30-day window.",
    "on_time_rate":
        "Fraction of taken doses that were on time (notes == 'on_time').",
    "skipped_count":
        "Count of DOSE_SKIPPED events (patient-initiated dismissals).",
    "priority_weighted_miss_score":
        "Sum of priority weights over all missed/skipped doses: High=3, Medium=2, Low=1. "
        "The HEADLINE feature — two patients with the same missed_count can differ greatly here.",
    "timing_consistency":
        "Variance of delay (minutes) across taken doses. Higher = more erratic timing.",
    "recent_trend":
        "Adherence rate in the last 7 days MINUS the prior 23 days. "
        "Negative = declining. Catches early deterioration.",
}

CLASS_CONFIG = {
    "good":              {"emoji": "✅", "color": "#00D4AA", "bg": "#0D2B27"},
    "needs_attention":   {"emoji": "⚠️", "color": "#FF8C42", "bg": "#2B1E0D"},
    "at_risk":           {"emoji": "🔴", "color": "#FF4466", "bg": "#2B0D16"},
}
CLASS_NAMES  = ["good", "needs_attention", "at_risk"]
LABEL_MAP    = {"good": 0, "needs_attention": 1, "at_risk": 2}
LABEL_INV    = {v: k for k, v in LABEL_MAP.items()}

# ── Preset patients ───────────────────────────────────────────────────────────
PRESET_GOOD = {
    "adherence_rate":               0.95,
    "missed_count":                 1.0,
    "on_time_rate":                 0.88,
    "skipped_count":                0.0,
    "priority_weighted_miss_score": 2.0,
    "timing_consistency":           8.5,
    "recent_trend":                 0.04,
}

PRESET_AT_RISK = {
    "adherence_rate":               0.42,
    "missed_count":                 14.0,
    "on_time_rate":                 0.22,
    "skipped_count":                9.0,
    "priority_weighted_miss_score": 38.0,
    "timing_consistency":           185.0,
    "recent_trend":                 -0.31,
}

# ── Class-average reference values (from mock dataset, for context table) ─────
CLASS_AVERAGES = {
    "good":            dict(zip(FEATURE_COLS, [0.928, 1.3, 0.858, 0.9,  3.6,  12.4, 0.044])),
    "needs_attention": dict(zip(FEATURE_COLS, [0.754, 5.8, 0.617, 4.1, 16.8,  56.2, -0.089])),
    "at_risk":         dict(zip(FEATURE_COLS, [0.462, 13.6, 0.320, 9.3, 43.1, 163.4, -0.234])),
}


# ══════════════════════════════════════════════════════════════════════════════
# Load model (cached so it only loads once)
# ══════════════════════════════════════════════════════════════════════════════

@st.cache_resource
def load_model():
    return joblib.load(Path(__file__).parent / "model.pkl")


# ══════════════════════════════════════════════════════════════════════════════
# Prediction helpers
# ══════════════════════════════════════════════════════════════════════════════

def predict(model, features: dict):
    X = pd.DataFrame([features])[FEATURE_COLS]
    proba      = model.predict_proba(X)[0]           # [P(good), P(needs_attn), P(at_risk)]
    pred_idx   = int(np.argmax(proba))
    pred_label = LABEL_INV[pred_idx]
    confidence = float(proba[pred_idx])
    risk_score = float((proba[1] * 1 + proba[2] * 2) / 2 * 100)  # 0–100
    return pred_label, confidence, risk_score, proba


def get_importances(model):
    rf  = model.named_steps["clf"]
    imp = rf.feature_importances_
    return dict(zip(FEATURE_COLS, imp))


def get_top_factors(features: dict, pred_label: str, proba, importances: dict):
    """
    Generate plain-language explanations of the top contributing factors.
    Logic: score each feature by how far it deviates from the 'good' range,
    weighted by its importance. Return top 4.
    """
    factors = []
    pwms = features["priority_weighted_miss_score"]
    adh  = features["adherence_rate"]
    miss = features["missed_count"]
    skip = features["skipped_count"]
    otr  = features["on_time_rate"]
    tc   = features["timing_consistency"]
    rt   = features["recent_trend"]

    # -- priority_weighted_miss_score ------------------------------------------
    if pwms >= 30:
        factors.append((importances["priority_weighted_miss_score"] * 3,
            f"Priority-weighted miss score is {pwms:.1f} — "
            "multiple HIGH-priority doses missed, significantly raising risk"))
    elif pwms >= 15:
        factors.append((importances["priority_weighted_miss_score"] * 2,
            f"Priority-weighted miss score is {pwms:.1f} — "
            "a mix of medium- and high-priority doses missed"))
    elif pwms >= 6:
        factors.append((importances["priority_weighted_miss_score"] * 1,
            f"Priority-weighted miss score is {pwms:.1f} — "
            "some low-priority doses missed; minor concern"))

    # -- adherence_rate --------------------------------------------------------
    if adh < 0.65:
        factors.append((importances["adherence_rate"] * 3,
            f"Adherence rate is {adh*100:.0f}% — "
            "well below the 80% clinical threshold (Osterberg & Blaschke, NEJM 2005)"))
    elif adh < 0.80:
        factors.append((importances["adherence_rate"] * 2,
            f"Adherence rate is {adh*100:.0f}% — below the 80% adherence threshold"))
    elif adh < 0.85:
        factors.append((importances["adherence_rate"] * 0.8,
            f"Adherence rate is {adh*100:.0f}% — borderline; close to threshold"))

    # -- missed_count ----------------------------------------------------------
    if miss >= 12:
        factors.append((importances["missed_count"] * 2.5,
            f"{int(miss)} doses missed in 30 days — high frequency"))
    elif miss >= 6:
        factors.append((importances["missed_count"] * 1.5,
            f"{int(miss)} doses missed in 30 days — moderate frequency"))

    # -- recent_trend ----------------------------------------------------------
    if rt <= -0.25:
        factors.append((importances["recent_trend"] * 3,
            f"Adherence dropped {abs(rt)*100:.0f}% in the last 7 days — "
            "sharp recent deterioration"))
    elif rt <= -0.10:
        factors.append((importances["recent_trend"] * 1.8,
            f"Adherence declined {abs(rt)*100:.0f}% recently — early warning signal"))
    elif rt >= 0.15:
        factors.append((importances["recent_trend"] * -1,   # positive factor
            f"Adherence improved {rt*100:.0f}% in the last 7 days — recovering trend"))

    # -- on_time_rate ----------------------------------------------------------
    if otr < 0.40:
        factors.append((importances["on_time_rate"] * 2,
            f"Only {otr*100:.0f}% of taken doses were on time — "
            "very poor punctuality"))
    elif otr < 0.65:
        factors.append((importances["on_time_rate"] * 1.2,
            f"{otr*100:.0f}% of taken doses were on time — punctuality needs improvement"))

    # -- timing_consistency ----------------------------------------------------
    if tc >= 150:
        factors.append((importances["timing_consistency"] * 2,
            f"Timing variance is {tc:.0f} min² — highly erratic dose timing"))
    elif tc >= 60:
        factors.append((importances["timing_consistency"] * 1,
            f"Timing variance is {tc:.0f} min² — inconsistent dose times"))

    # -- skipped_count ---------------------------------------------------------
    if skip >= 10:
        factors.append((importances["skipped_count"] * 2,
            f"{int(skip)} doses skipped (patient-dismissed) — "
            "high intentional non-adherence"))
    elif skip >= 5:
        factors.append((importances["skipped_count"] * 1,
            f"{int(skip)} doses skipped — worth discussing with patient"))

    if not factors:
        factors.append((1.0, "All indicators are within the expected range for a well-adherent patient"))

    # Sort by weight descending, return top 4 messages
    factors.sort(key=lambda x: -abs(x[0]))
    return [msg for _, msg in factors[:4]]


# ══════════════════════════════════════════════════════════════════════════════
# Chart: Feature importance
# ══════════════════════════════════════════════════════════════════════════════

def fig_feature_importance(importances: dict):
    cols   = list(importances.keys())
    imps   = list(importances.values())
    order  = np.argsort(imps)
    labels = [FEATURE_LABELS[cols[i]] for i in order]
    vals   = [imps[i] for i in order]
    colors = ["#FF4466" if "Priority" in FEATURE_LABELS[cols[i]] else "#4E91E0"
              for i in order]

    fig, ax = plt.subplots(figsize=(7, 3.8))
    fig.patch.set_facecolor("#0E1117")
    ax.set_facecolor("#0E1117")

    bars = ax.barh(labels, vals, color=colors, edgecolor="#1F2330",
                   linewidth=0.8, height=0.55)
    for bar, v in zip(bars, vals):
        ax.text(v + 0.003, bar.get_y() + bar.get_height() / 2,
                f"{v:.3f}", va="center", fontsize=8.5, color="white")

    ax.set_xlabel("Mean Decrease in Impurity", color="white", fontsize=9)
    ax.set_title("Feature Importance — what drives the model",
                 color="white", fontsize=10, fontweight="bold", pad=8)
    ax.tick_params(colors="white", labelsize=8.5)
    for spine in ax.spines.values():
        spine.set_edgecolor("#2A2F3E")

    red_patch   = mpatches.Patch(color="#FF4466", label="Headline feature")
    blue_patch  = mpatches.Patch(color="#4E91E0", label="Other features")
    ax.legend(handles=[red_patch, blue_patch], fontsize=8,
              facecolor="#1F2330", edgecolor="#2A2F3E", labelcolor="white",
              loc="lower right")

    plt.tight_layout()
    return fig


# ══════════════════════════════════════════════════════════════════════════════
# Chart: Probability breakdown
# ══════════════════════════════════════════════════════════════════════════════

def fig_proba_breakdown(proba):
    fig, ax = plt.subplots(figsize=(7, 1.6))
    fig.patch.set_facecolor("#0E1117")
    ax.set_facecolor("#0E1117")

    colors = [CLASS_CONFIG[c]["color"] for c in CLASS_NAMES]
    left   = 0.0
    for prob, cls, color in zip(proba, CLASS_NAMES, colors):
        ax.barh(0, prob, left=left, color=color, height=0.55, edgecolor="#0E1117")
        if prob > 0.05:
            ax.text(left + prob / 2, 0,
                    f"{cls.replace('_', ' ')}\n{prob*100:.1f}%",
                    ha="center", va="center", fontsize=8.5,
                    color="white", fontweight="bold")
        left += prob

    ax.set_xlim(0, 1)
    ax.set_yticks([])
    ax.set_xticks([0, 0.25, 0.5, 0.75, 1.0])
    ax.set_xticklabels(["0%", "25%", "50%", "75%", "100%"],
                       color="white", fontsize=8)
    ax.tick_params(colors="white")
    for spine in ax.spines.values():
        spine.set_edgecolor("#2A2F3E")
    ax.set_title("Prediction probability breakdown",
                 color="white", fontsize=9, pad=4)
    plt.tight_layout()
    return fig


# ══════════════════════════════════════════════════════════════════════════════
# UI: Sidebar — feature inputs
# ══════════════════════════════════════════════════════════════════════════════

def render_sidebar():
    st.sidebar.markdown("## 💊 Patient Feature Input")
    st.sidebar.caption("Adjust sliders to build a hypothetical patient profile.")

    col1, col2 = st.sidebar.columns(2)
    load_good    = col1.button("Load: Good patient",    use_container_width=True)
    load_at_risk = col2.button("Load: At-Risk patient", use_container_width=True)

    if load_good:
        for k, v in PRESET_GOOD.items():
            st.session_state[f"feat_{k}"] = v
    if load_at_risk:
        for k, v in PRESET_AT_RISK.items():
            st.session_state[f"feat_{k}"] = v

    st.sidebar.divider()

    def _default(key, fallback):
        return st.session_state.get(f"feat_{key}", fallback)

    st.sidebar.markdown("**Adherence**")
    adherence_rate = st.sidebar.slider(
        "Adherence Rate", 0.0, 1.0,
        value=_default("adherence_rate", 0.80),
        step=0.01, key="feat_adherence_rate",
        help=FEATURE_HELP["adherence_rate"])

    missed_count = st.sidebar.number_input(
        "Missed Count", 0, 30,
        value=int(_default("missed_count", 3)),
        key="feat_missed_count",
        help=FEATURE_HELP["missed_count"])

    st.sidebar.markdown("**Punctuality**")
    on_time_rate = st.sidebar.slider(
        "On-Time Rate", 0.0, 1.0,
        value=_default("on_time_rate", 0.70),
        step=0.01, key="feat_on_time_rate",
        help=FEATURE_HELP["on_time_rate"])

    skipped_count = st.sidebar.number_input(
        "Skipped Count", 0, 20,
        value=int(_default("skipped_count", 2)),
        key="feat_skipped_count",
        help=FEATURE_HELP["skipped_count"])

    timing_consistency = st.sidebar.number_input(
        "Timing Consistency (min²)", 0.0, 350.0,
        value=float(_default("timing_consistency", 30.0)),
        step=5.0, key="feat_timing_consistency",
        help=FEATURE_HELP["timing_consistency"])

    st.sidebar.markdown("**Priority & Trend**")
    pwms = st.sidebar.number_input(
        "Priority-Weighted Miss Score", 0.0, 90.0,
        value=float(_default("priority_weighted_miss_score", 6.0)),
        step=0.5, key="feat_priority_weighted_miss_score",
        help=FEATURE_HELP["priority_weighted_miss_score"])

    recent_trend = st.sidebar.slider(
        "Recent Trend", -1.0, 1.0,
        value=_default("recent_trend", 0.0),
        step=0.01, key="feat_recent_trend",
        help=FEATURE_HELP["recent_trend"])

    st.sidebar.divider()
    st.sidebar.caption(
        "**Priority-Weighted Miss Score** explained:\n\n"
        "Each missed or skipped dose is weighted by its priority:\n"
        "High = 3 · Medium = 2 · Low = 1\n\n"
        "Two patients with the same Missed Count can have very different "
        "scores depending on which doses they missed.")

    return {
        "adherence_rate":               float(adherence_rate),
        "missed_count":                 float(missed_count),
        "on_time_rate":                 float(on_time_rate),
        "skipped_count":                float(skipped_count),
        "priority_weighted_miss_score": float(pwms),
        "timing_consistency":           float(timing_consistency),
        "recent_trend":                 float(recent_trend),
    }


# ══════════════════════════════════════════════════════════════════════════════
# UI: Main area
# ══════════════════════════════════════════════════════════════════════════════

def render_main(features, model):
    pred_label, confidence, risk_score, proba = predict(model, features)
    importances = get_importances(model)
    cfg         = CLASS_CONFIG[pred_label]

    # ── Header ────────────────────────────────────────────────────────────────
    st.markdown(
        '<p style="background:#1F2330; color:#5A6178; padding:6px 14px; '
        'border-radius:6px; font-size:12px; margin-bottom:4px;">'
        '⚠️ <strong>SYNTHETIC DATA DEMO</strong> — This tool was trained on '
        'artificially generated data for a graduation project. '
        'It is <strong>not clinically validated</strong> and must not be used '
        'for real medical decisions.</p>',
        unsafe_allow_html=True)

    st.markdown("# 💊 CareHub — Adherence Risk Classifier")
    st.caption(
        "Caregiver decision-support tool · Random Forest · "
        "Trained on synthetic data · 3-class risk classification")
    st.divider()

    # ── Result panel ──────────────────────────────────────────────────────────
    st.markdown("## Prediction Result")
    r1, r2, r3 = st.columns([2, 1.3, 1.3])

    with r1:
        st.markdown(
            f'<div style="background:{cfg["bg"]}; border:2px solid {cfg["color"]}; '
            f'border-radius:12px; padding:20px 24px; text-align:center;">'
            f'<div style="font-size:36px">{cfg["emoji"]}</div>'
            f'<div style="font-size:26px; font-weight:800; color:{cfg["color"]}; '
            f'margin-top:6px;">{pred_label.replace("_", " ").upper()}</div>'
            f'<div style="font-size:12px; color:#5A6178; margin-top:4px;">'
            f'Predicted adherence risk class</div>'
            f'</div>',
            unsafe_allow_html=True)

    with r2:
        st.markdown(
            f'<div style="background:#111318; border:1px solid #1F2330; '
            f'border-radius:12px; padding:20px 24px; text-align:center; height:100%;">'
            f'<div style="font-size:11px; color:#5A6178; text-transform:uppercase; '
            f'letter-spacing:1px;">Confidence</div>'
            f'<div style="font-size:42px; font-weight:800; color:{cfg["color"]};">'
            f'{confidence*100:.1f}%</div>'
            f'<div style="font-size:11px; color:#5A6178;">P(predicted class)</div>'
            f'</div>',
            unsafe_allow_html=True)

    with r3:
        risk_color = (
            CLASS_CONFIG["good"]["color"]            if risk_score < 33
            else CLASS_CONFIG["needs_attention"]["color"] if risk_score < 66
            else CLASS_CONFIG["at_risk"]["color"])
        st.markdown(
            f'<div style="background:#111318; border:1px solid #1F2330; '
            f'border-radius:12px; padding:20px 24px; text-align:center; height:100%;">'
            f'<div style="font-size:11px; color:#5A6178; text-transform:uppercase; '
            f'letter-spacing:1px;">Risk Score</div>'
            f'<div style="font-size:42px; font-weight:800; color:{risk_color};">'
            f'{risk_score:.0f}<span style="font-size:18px;">/100</span></div>'
            f'<div style="font-size:11px; color:#5A6178;">'
            f'P(needs·attn)×50 + P(at·risk)×100</div>'
            f'</div>',
            unsafe_allow_html=True)

    st.markdown("<br>", unsafe_allow_html=True)

    # ── Probability breakdown chart ───────────────────────────────────────────
    st.pyplot(fig_proba_breakdown(proba), use_container_width=True)

    st.divider()

    # ── Why section ───────────────────────────────────────────────────────────
    left, right = st.columns([1.1, 1])

    with left:
        st.markdown("### Why this prediction?")
        st.caption("Top factors identified by the model for this patient profile:")

        factors = get_top_factors(features, pred_label, proba, importances)
        for factor in factors:
            icon = "🔴" if any(w in factor.lower() for w in
                               ["high", "sharp", "well below", "dropped", "only"]) \
                   else ("🟡" if any(w in factor.lower() for w in
                                     ["below", "some", "moderate", "mix"]) \
                   else "🟢")
            st.markdown(
                f'<div style="background:#111318; border-left:3px solid '
                f'{cfg["color"]}; padding:10px 14px; border-radius:0 8px 8px 0; '
                f'margin-bottom:8px; font-size:13px; color:#E8ECF4;">'
                f'{icon} {factor}</div>',
                unsafe_allow_html=True)

        # Priority weighting explainer
        st.markdown("<br>", unsafe_allow_html=True)
        st.markdown("**Priority weighting (headline feature):**")
        pw_cols = st.columns(3)
        for col, (lbl, w, color) in zip(pw_cols, [
                ("High", "×3", "#FF4466"),
                ("Medium", "×2", "#FF8C42"),
                ("Low", "×1", "#00D4AA")]):
            col.markdown(
                f'<div style="text-align:center; background:#111318; '
                f'border:1px solid {color}; border-radius:8px; padding:8px;">'
                f'<div style="font-size:11px; color:{color};">{lbl}</div>'
                f'<div style="font-size:20px; font-weight:800; color:{color};">{w}</div>'
                f'</div>', unsafe_allow_html=True)

    with right:
        st.markdown("### Feature Importance")
        st.caption("Which inputs the model relies on most — across all patients:")
        st.pyplot(fig_feature_importance(importances), use_container_width=True)

    st.divider()

    # ── Patient vs class averages table ───────────────────────────────────────
    st.markdown("### Patient Profile vs. Class Averages")
    st.caption("How this patient compares to synthetic class-average profiles:")

    rows = []
    for feat in FEATURE_COLS:
        val = features[feat]
        good_avg    = CLASS_AVERAGES["good"][feat]
        attn_avg    = CLASS_AVERAGES["needs_attention"][feat]
        risk_avg    = CLASS_AVERAGES["at_risk"][feat]
        importance  = importances[feat]
        rows.append({
            "Feature":       FEATURE_LABELS[feat],
            "This patient":  round(val, 3),
            "good avg":      round(good_avg, 3),
            "needs_attn avg":round(attn_avg, 3),
            "at_risk avg":   round(risk_avg, 3),
            "Importance":    round(importance, 3),
        })

    df_table = pd.DataFrame(rows).set_index("Feature")
    st.dataframe(
        df_table.style
            .background_gradient(subset=["Importance"], cmap="Blues")
            .format(precision=3),
        use_container_width=True,
        height=290,
    )

    st.divider()

    # ── Footer ────────────────────────────────────────────────────────────────
    st.markdown(
        '<p style="color:#5A6178; font-size:11px; text-align:center;">'
        'CareHub Adherence Risk Classifier · Graduation Project Demo · '
        'Trained on <strong>synthetic data</strong> · '
        'Not clinically validated · Not for medical use · '
        f'Model: RandomForestClassifier · CV F1 macro: 0.9436 · '
        f'at_risk recall: 0.9688</p>',
        unsafe_allow_html=True)


# ══════════════════════════════════════════════════════════════════════════════
# Entry point
# ══════════════════════════════════════════════════════════════════════════════

def main():
    model    = load_model()
    features = render_sidebar()
    render_main(features, model)


if __name__ == "__main__":
    main()
