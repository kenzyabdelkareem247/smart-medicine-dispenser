"""
evaluate.py
Full evaluation suite for the CareHub adherence-risk classifier.

Produces:
    figures/confusion_matrix.png
    figures/per_class_metrics.png
    figures/feature_importance.png
    figures/cv_scores.png
    figures/roc_curves.png
    figures/calibration_plot.png
    evaluation_report.json

All data is SYNTHETIC. Not clinically validated.
"""

import json
import warnings
warnings.filterwarnings('ignore')

import joblib
import numpy as np
import pandas as pd
import matplotlib.pyplot as plt
import matplotlib.patches as mpatches
import seaborn as sns
from pathlib import Path

from sklearn.ensemble import RandomForestClassifier
from sklearn.model_selection import StratifiedKFold, cross_validate
from sklearn.metrics import (
    confusion_matrix, classification_report,
    ConfusionMatrixDisplay,
    precision_score, recall_score, f1_score,
    balanced_accuracy_score,
    roc_curve, auc,
    RocCurveDisplay,
    brier_score_loss,
)
from sklearn.calibration import calibration_curve
from sklearn.preprocessing import label_binarize

# ── Config ─────────────────────────────────────────────────────────────────────
SEED         = 42
FIGURES      = Path('figures')
FIGURES.mkdir(exist_ok=True)
FEATURE_COLS = [
    'adherence_rate', 'missed_count', 'on_time_rate', 'skipped_count',
    'priority_weighted_miss_score', 'timing_consistency', 'recent_trend',
]
FEATURE_LABELS = [
    'Adherence Rate', 'Missed Count', 'On-Time Rate', 'Skipped Count',
    'Priority-Weighted\nMiss Score', 'Timing Consistency', 'Recent Trend',
]
CLASS_NAMES  = ['good', 'needs_attention', 'at_risk']
CLASS_COLORS = {'good': '#00D4AA', 'needs_attention': '#FF8C42', 'at_risk': '#FF4466'}
PALETTE      = [CLASS_COLORS[c] for c in CLASS_NAMES]

sns.set_theme(style='darkgrid', font_scale=1.05)
plt.rcParams.update({'figure.dpi': 110, 'savefig.dpi': 150, 'savefig.bbox': 'tight'})


# ══════════════════════════════════════════════════════════════════════════════
# Helpers
# ══════════════════════════════════════════════════════════════════════════════

def load():
    model   = joblib.load('model.pkl')
    train   = pd.read_csv('train.csv', index_col='patient_id')
    test    = pd.read_csv('test.csv',  index_col='patient_id')
    full    = pd.read_csv('mock_patients.csv', index_col='patient_id')
    X_train = train[FEATURE_COLS];  y_train = train['label_enc']
    X_test  = test[FEATURE_COLS];   y_test  = test['label_enc']
    X_full  = full[FEATURE_COLS];   y_full  = full['label'].map(
                    {'good': 0, 'needs_attention': 1, 'at_risk': 2})
    print(f"Model loaded  | Train {len(X_train)} | Test {len(X_test)}")
    return model, X_train, X_test, y_train, y_test, X_full, y_full


def save_fig(name):
    plt.savefig(FIGURES / name)
    print(f"  Saved figures/{name}")


# ══════════════════════════════════════════════════════════════════════════════
# 1. Confusion Matrix
# ══════════════════════════════════════════════════════════════════════════════

def plot_confusion_matrix(model, X_test, y_test):
    print("\n[1/6] Confusion matrix")
    y_pred = model.predict(X_test)
    cm     = confusion_matrix(y_test, y_pred)
    cm_pct = cm.astype(float) / cm.sum(axis=1, keepdims=True) * 100

    fig, axes = plt.subplots(1, 2, figsize=(13, 5))

    # Raw counts
    ConfusionMatrixDisplay(cm, display_labels=CLASS_NAMES).plot(
        ax=axes[0], colorbar=False, cmap='Blues')
    axes[0].set_title('Confusion Matrix — Counts', fontweight='bold')
    axes[0].set_xticklabels(CLASS_NAMES, rotation=20, ha='right')
    axes[0].set_yticklabels(CLASS_NAMES, rotation=0)

    # Row-normalised (recall view)
    im = axes[1].imshow(cm_pct, cmap='Blues', vmin=0, vmax=100)
    for i in range(3):
        for j in range(3):
            clr = 'white' if cm_pct[i, j] > 60 else 'black'
            axes[1].text(j, i, f'{cm_pct[i,j]:.1f}%',
                         ha='center', va='center', color=clr, fontsize=12)
    axes[1].set_xticks(range(3)); axes[1].set_xticklabels(CLASS_NAMES, rotation=20, ha='right')
    axes[1].set_yticks(range(3)); axes[1].set_yticklabels(CLASS_NAMES)
    axes[1].set_xlabel('Predicted'); axes[1].set_ylabel('True')
    axes[1].set_title('Confusion Matrix — Row-Normalised (Recall view)', fontweight='bold')
    plt.colorbar(im, ax=axes[1], fraction=0.046, label='% of true class')

    fig.suptitle('CareHub Classifier — Confusion Matrix (synthetic data)',
                 fontsize=13, fontweight='bold', y=1.02)
    plt.tight_layout()
    save_fig('confusion_matrix.png')
    plt.show()

    # Print key numbers
    at_risk_recall = cm_pct[2, 2]
    print(f"  at_risk correct: {cm[2,2]}/{cm[2].sum()}  "
          f"(recall = {at_risk_recall:.1f}%)")
    print(f"  at_risk misclassified as needs_attention: {cm[2,1]}")
    return y_pred


# ══════════════════════════════════════════════════════════════════════════════
# 2. Per-class Precision / Recall / F1 bar chart
# ══════════════════════════════════════════════════════════════════════════════

def plot_per_class_metrics(y_test, y_pred):
    print("\n[2/6] Per-class precision / recall / F1")

    report = classification_report(
        y_test, y_pred, target_names=CLASS_NAMES,
        output_dict=True, digits=3)

    metrics = ['precision', 'recall', 'f1-score']
    x       = np.arange(len(CLASS_NAMES))
    width   = 0.24

    fig, ax = plt.subplots(figsize=(10, 5))
    for k, metric in enumerate(metrics):
        vals = [report[cls][metric] for cls in CLASS_NAMES]
        bars = ax.bar(x + (k - 1) * width, vals, width,
                      label=metric.replace('-score', ''),
                      color=['#6390F0', '#F0A063', '#63C9A0'][k],
                      edgecolor='white', linewidth=0.8)
        for bar, v in zip(bars, vals):
            ax.text(bar.get_x() + bar.get_width() / 2,
                    bar.get_height() + 0.007,
                    f'{v:.3f}', ha='center', va='bottom', fontsize=8.5)

    # Highlight primary metric target
    ax.axhline(0.80, color='#FF4466', linestyle='--', linewidth=1.2,
               label='at_risk recall target (0.80)')

    ax.set_xticks(x)
    ax.set_xticklabels(CLASS_NAMES, fontsize=11)
    ax.set_ylim(0, 1.12)
    ax.set_ylabel('Score')
    ax.set_title('Per-Class Precision / Recall / F1\n'
                 '(primary metric: at_risk recall >= 0.80)',
                 fontweight='bold')
    ax.legend(loc='lower right')
    sns.despine()
    plt.tight_layout()
    save_fig('per_class_metrics.png')
    plt.show()

    # Print summary
    print(classification_report(y_test, y_pred, target_names=CLASS_NAMES, digits=3))
    print(f"  Balanced accuracy: {balanced_accuracy_score(y_test, y_pred):.4f}")


# ══════════════════════════════════════════════════════════════════════════════
# 3. Cross-validation scores (5-fold, multiple metrics)
# ══════════════════════════════════════════════════════════════════════════════

def plot_cv_scores(model, X_full, y_full):
    print("\n[3/6] Cross-validation (5-fold, full dataset)")
    cv = StratifiedKFold(n_splits=5, shuffle=True, random_state=SEED)

    scoring = {
        'f1_macro':      'f1_macro',
        'balanced_acc':  'balanced_accuracy',
        'f1_good':       'f1_weighted',        # proxy; detailed per-class below
        'recall_macro':  'recall_macro',
    }

    results = cross_validate(model, X_full, y_full, cv=cv,
                             scoring=scoring, n_jobs=-1)

    fig, axes = plt.subplots(1, 2, figsize=(13, 4.5))

    # Left: swarm + mean bar for each metric
    ax = axes[0]
    metric_keys = ['f1_macro', 'balanced_acc', 'recall_macro']
    metric_labels = ['F1 Macro', 'Balanced Acc', 'Recall Macro']
    positions = np.arange(len(metric_keys))

    for pos, key, lbl in zip(positions, metric_keys, metric_labels):
        vals = results[f'test_{key}']
        ax.bar(pos, vals.mean(), color='#4E91E0', alpha=0.3,
               edgecolor='#4E91E0', linewidth=1.5, width=0.5)
        ax.scatter(np.full(5, pos) + np.random.default_rng(0).uniform(-0.08, 0.08, 5),
                   vals, color='#4E91E0', zorder=5, s=50)
        ax.errorbar(pos, vals.mean(), yerr=vals.std(),
                    color='#4E91E0', capsize=6, linewidth=2, zorder=6)
        ax.text(pos, vals.mean() - 0.04,
                f'{vals.mean():.3f}\n±{vals.std():.3f}',
                ha='center', va='top', fontsize=9, fontweight='bold')

    ax.set_xticks(positions)
    ax.set_xticklabels(metric_labels)
    ax.set_ylim(0.7, 1.05)
    ax.set_ylabel('Score')
    ax.set_title('5-Fold CV Scores (full dataset)', fontweight='bold')
    ax.axhline(0.80, color='#FF4466', linestyle='--', linewidth=1, alpha=0.7,
               label='target threshold')
    ax.legend(fontsize=9)
    sns.despine(ax=ax)

    # Right: fold-by-fold line plot
    ax = axes[1]
    folds = np.arange(1, 6)
    for key, lbl, color in zip(
            metric_keys, metric_labels,
            ['#4E91E0', '#00D4AA', '#FF8C42']):
        ax.plot(folds, results[f'test_{key}'],
                marker='o', linewidth=2, label=lbl, color=color)

    ax.set_xticks(folds)
    ax.set_xlabel('Fold')
    ax.set_ylabel('Score')
    ax.set_ylim(0.7, 1.05)
    ax.set_title('Score Stability Across Folds', fontweight='bold')
    ax.legend()
    ax.axhline(0.80, color='#FF4466', linestyle='--', linewidth=1, alpha=0.7)
    sns.despine(ax=ax)

    fig.suptitle('Cross-Validation Results (synthetic data)',
                 fontsize=13, fontweight='bold', y=1.02)
    plt.tight_layout()
    save_fig('cv_scores.png')
    plt.show()

    for key, lbl in zip(metric_keys, metric_labels):
        v = results[f'test_{key}']
        print(f"  {lbl:<18} {v.mean():.4f} +/- {v.std():.4f}"
              f"  [min {v.min():.4f}  max {v.max():.4f}]")


# ══════════════════════════════════════════════════════════════════════════════
# 4. Feature Importance  (the defence centrepiece)
# ══════════════════════════════════════════════════════════════════════════════

def plot_feature_importance(model):
    print("\n[4/6] Feature importance")
    rf         = model.named_steps['clf']
    importances = rf.feature_importances_
    std         = np.std([t.feature_importances_ for t in rf.estimators_], axis=0)
    order       = np.argsort(importances)[::-1]

    fig, axes = plt.subplots(1, 2, figsize=(14, 5))

    # Left: ranked horizontal bar chart with std error bars
    ax = axes[0]
    sorted_imp    = importances[order]
    sorted_std    = std[order]
    sorted_labels = [FEATURE_LABELS[i] for i in order]
    colors_bar    = ['#FF4466' if 'Priority' in lbl else '#4E91E0'
                     for lbl in sorted_labels]

    bars = ax.barh(range(len(order)), sorted_imp, xerr=sorted_std,
                   color=colors_bar, edgecolor='white', linewidth=0.8,
                   error_kw=dict(ecolor='grey', capsize=4, linewidth=1.2),
                   height=0.6)
    ax.set_yticks(range(len(order)))
    ax.set_yticklabels(sorted_labels, fontsize=10)
    ax.set_xlabel('Mean Decrease in Impurity (importance)')
    ax.set_title('Feature Importance\n(error bars = std across trees)',
                 fontweight='bold')

    for i, (imp, s_imp) in enumerate(zip(sorted_imp, sorted_std)):
        ax.text(imp + s_imp + 0.003, i, f'{imp:.3f}',
                va='center', fontsize=9)

    # Legend
    headline_patch = mpatches.Patch(color='#FF4466',
                                    label='priority_weighted_miss_score (headline)')
    other_patch    = mpatches.Patch(color='#4E91E0', label='other features')
    ax.legend(handles=[headline_patch, other_patch], loc='lower right', fontsize=9)
    sns.despine(ax=ax)

    # Right: percentage pie / donut
    ax = axes[1]
    pct = importances / importances.sum() * 100
    wedge_colors = ['#FF4466' if 'Priority' in FEATURE_LABELS[i] else
                    sns.color_palette('muted')[j % 6]
                    for j, i in enumerate(order)]
    wedges, texts, autotexts = ax.pie(
        pct[order], labels=sorted_labels,
        autopct=lambda p: f'{p:.1f}%' if p > 4 else '',
        colors=wedge_colors, startangle=140,
        wedgeprops=dict(width=0.55, edgecolor='white', linewidth=1.2),
        textprops=dict(fontsize=8.5),
    )
    for at in autotexts:
        at.set_fontsize(8)
    ax.set_title('Feature Importance Share (%)', fontweight='bold')

    fig.suptitle('Feature Importance — CareHub Random Forest (synthetic data)\n'
                 'priority_weighted_miss_score highlighted in red',
                 fontsize=12, fontweight='bold', y=1.03)
    plt.tight_layout()
    save_fig('feature_importance.png')
    plt.show()

    print("\n  Ranked feature importances:")
    for rank, i in enumerate(order, 1):
        tag = '  <-- HEADLINE' if 'priority' in FEATURE_COLS[i] else ''
        print(f"  {rank}. {FEATURE_COLS[i]:<36} {importances[i]:.4f} "
              f"+/- {std[i]:.4f}{tag}")


# ══════════════════════════════════════════════════════════════════════════════
# 5. ROC curves (one-vs-rest)
# ══════════════════════════════════════════════════════════════════════════════

def plot_roc_curves(model, X_test, y_test):
    print("\n[5/6] ROC curves (one-vs-rest)")
    y_prob = model.predict_proba(X_test)
    y_bin  = label_binarize(y_test, classes=[0, 1, 2])

    fig, ax = plt.subplots(figsize=(7, 5.5))
    for i, (cls, color) in enumerate(CLASS_COLORS.items()):
        fpr, tpr, _ = roc_curve(y_bin[:, i], y_prob[:, i])
        roc_auc     = auc(fpr, tpr)
        ax.plot(fpr, tpr, color=color, linewidth=2.2,
                label=f'{cls}  (AUC = {roc_auc:.3f})')

    ax.plot([0, 1], [0, 1], 'k--', linewidth=1, alpha=0.5, label='Random')
    ax.set_xlabel('False Positive Rate')
    ax.set_ylabel('True Positive Rate')
    ax.set_title('ROC Curves — One-vs-Rest (synthetic data)', fontweight='bold')
    ax.legend(loc='lower right')
    sns.despine()
    plt.tight_layout()
    save_fig('roc_curves.png')
    plt.show()


# ══════════════════════════════════════════════════════════════════════════════
# 6. Calibration plot (reliability diagram)
# ══════════════════════════════════════════════════════════════════════════════

def plot_calibration(model, X_test, y_test):
    print("\n[6/6] Calibration plot")
    y_prob = model.predict_proba(X_test)
    y_bin  = label_binarize(y_test, classes=[0, 1, 2])

    fig, ax = plt.subplots(figsize=(7, 5.5))
    ax.plot([0, 1], [0, 1], 'k--', linewidth=1.2, label='Perfect calibration')

    for i, (cls, color) in enumerate(CLASS_COLORS.items()):
        prob_true, prob_pred = calibration_curve(
            y_bin[:, i], y_prob[:, i], n_bins=8, strategy='quantile')
        brier = brier_score_loss(y_bin[:, i], y_prob[:, i])
        ax.plot(prob_pred, prob_true, marker='o', linewidth=2,
                color=color, label=f'{cls}  (Brier={brier:.3f})')

    ax.set_xlabel('Mean Predicted Probability')
    ax.set_ylabel('Fraction of Positives')
    ax.set_title('Calibration Plot (Reliability Diagram)\n'
                 'How well predicted probabilities match true frequencies',
                 fontweight='bold')
    ax.legend()
    sns.despine()
    plt.tight_layout()
    save_fig('calibration_plot.png')
    plt.show()


# ══════════════════════════════════════════════════════════════════════════════
# Save evaluation report
# ══════════════════════════════════════════════════════════════════════════════

def save_report(model, X_test, y_test, y_pred, X_full, y_full):
    cv  = StratifiedKFold(n_splits=5, shuffle=True, random_state=SEED)
    cvr = cross_validate(model, X_full, y_full, cv=cv,
                         scoring=['f1_macro', 'balanced_accuracy', 'recall_macro'],
                         n_jobs=-1)

    report_dict = classification_report(
        y_test, y_pred, target_names=CLASS_NAMES, output_dict=True)

    rf          = model.named_steps['clf']
    imp_order   = np.argsort(rf.feature_importances_)[::-1]

    report = {
        'data_note':       'SYNTHETIC — not clinically validated',
        'test_set_size':   int(len(y_test)),
        'balanced_accuracy': round(float(balanced_accuracy_score(y_test, y_pred)), 4),
        'per_class': {
            cls: {k: round(float(report_dict[cls][k]), 4)
                  for k in ['precision', 'recall', 'f1-score', 'support']}
            for cls in CLASS_NAMES
        },
        'macro_avg':       {k: round(float(report_dict['macro avg'][k]), 4)
                            for k in ['precision', 'recall', 'f1-score']},
        'primary_metric':  {
            'name':   'at_risk recall',
            'value':  round(float(report_dict['at_risk']['recall']), 4),
            'target': 0.80,
            'met':    report_dict['at_risk']['recall'] >= 0.80,
        },
        'cross_validation': {
            'folds':         5,
            'f1_macro':      {
                'mean': round(float(cvr['test_f1_macro'].mean()), 4),
                'std':  round(float(cvr['test_f1_macro'].std()), 4),
            },
            'balanced_accuracy': {
                'mean': round(float(cvr['test_balanced_accuracy'].mean()), 4),
                'std':  round(float(cvr['test_balanced_accuracy'].std()), 4),
            },
        },
        'feature_importance_ranking': [
            FEATURE_COLS[i] for i in imp_order
        ],
        'figures_saved': [
            'confusion_matrix.png', 'per_class_metrics.png',
            'feature_importance.png', 'cv_scores.png',
            'roc_curves.png', 'calibration_plot.png',
        ],
    }

    with open('evaluation_report.json', 'w') as f:
        json.dump(report, f, indent=2)
    print("\nSaved evaluation_report.json")
    return report


# ══════════════════════════════════════════════════════════════════════════════
# Main
# ══════════════════════════════════════════════════════════════════════════════

def main():
    print("=" * 60)
    print("CareHub Classifier — Evaluation")
    print("Data: SYNTHETIC  |  Not clinically validated")
    print("=" * 60)

    model, X_train, X_test, y_train, y_test, X_full, y_full = load()

    y_pred = plot_confusion_matrix(model, X_test, y_test)
    plot_per_class_metrics(y_test, y_pred)
    plot_cv_scores(model, X_full, y_full)
    plot_feature_importance(model)
    plot_roc_curves(model, X_test, y_test)
    plot_calibration(model, X_test, y_test)

    report = save_report(model, X_test, y_test, y_pred, X_full, y_full)

    print("\n" + "=" * 60)
    print("Evaluation complete.")
    print(f"  at_risk recall : {report['primary_metric']['value']:.4f}  "
          f"({'[OK] meets target' if report['primary_metric']['met'] else '[WARN] below target'})")
    print(f"  Macro F1       : {report['macro_avg']['f1-score']:.4f}")
    print(f"  CV F1 macro    : {report['cross_validation']['f1_macro']['mean']:.4f} "
          f"+/- {report['cross_validation']['f1_macro']['std']:.4f}")
    print(f"  Top feature    : {report['feature_importance_ranking'][0]}")
    print(f"  Figures saved  : figures/")
    print("=" * 60)


if __name__ == '__main__':
    main()
