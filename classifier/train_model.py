"""
train_model.py
Train a Random Forest adherence-risk classifier on the synthetic CareHub dataset.

All data is SYNTHETIC. This model is for demonstration only.

Output:
    model.pkl       — trained pipeline (scaler + RandomForestClassifier)
    model_meta.json — training metadata logged for reproducibility
"""

import json
import time
import warnings
warnings.filterwarnings('ignore')

import joblib
import numpy as np
import pandas as pd
from sklearn.ensemble import RandomForestClassifier
from sklearn.model_selection import GridSearchCV, StratifiedKFold, cross_validate
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import StandardScaler
from sklearn.metrics import classification_report, balanced_accuracy_score

# -- Constants ----------------------------------------------------------------─
SEED        = 42
LABEL_MAP   = {'good': 0, 'needs_attention': 1, 'at_risk': 2}
LABEL_INV   = {v: k for k, v in LABEL_MAP.items()}
FEATURE_COLS = [
    'adherence_rate',
    'missed_count',
    'on_time_rate',
    'skipped_count',
    'priority_weighted_miss_score',
    'timing_consistency',
    'recent_trend',
]


# ══════════════════════════════════════════════════════════════════════════════
# 1. Load data
# ══════════════════════════════════════════════════════════════════════════════

def load_splits():
    train = pd.read_csv('train.csv', index_col='patient_id')
    test  = pd.read_csv('test.csv',  index_col='patient_id')

    X_train = train[FEATURE_COLS]
    y_train = train['label_enc']
    X_test  = test[FEATURE_COLS]
    y_test  = test['label_enc']

    print(f"Train: {len(X_train)} rows | Test: {len(X_test)} rows")
    print(f"Train class counts: { dict(y_train.value_counts().sort_index()) }")
    print(f"Test  class counts: { dict(y_test.value_counts().sort_index()) }")
    return X_train, X_test, y_train, y_test


# ══════════════════════════════════════════════════════════════════════════════
# 2. Baseline model
# Random Forest with sensible defaults before any tuning.
# class_weight='balanced' compensates for class imbalance without resampling.
# ══════════════════════════════════════════════════════════════════════════════

def build_baseline():
    """
    Sensible defaults chosen for tabular classification with class imbalance:
      n_estimators=200    — enough trees for stable OOB estimates
      max_depth=None      — let trees grow fully; RF's bootstrap handles overfitting
      min_samples_leaf=2  — slight smoothing to reduce noise sensitivity
      class_weight='balanced' — upweights minority classes (at_risk)
    """
    rf = RandomForestClassifier(
        n_estimators=200,
        max_depth=None,
        min_samples_leaf=2,
        max_features='sqrt',      # standard for classification
        class_weight='balanced',
        random_state=SEED,
        n_jobs=-1,
    )
    # Pipeline: StandardScaler is a no-op for RF (trees are scale-invariant)
    # but keeps the pipeline consistent if we swap to a scale-sensitive model later.
    pipe = Pipeline([
        ('scaler', StandardScaler()),
        ('clf',    rf),
    ])
    return pipe


# ══════════════════════════════════════════════════════════════════════════════
# 3. Cross-validation on baseline
# ══════════════════════════════════════════════════════════════════════════════

def cross_validate_baseline(pipe, X_train, y_train):
    print("\n-- Baseline 5-fold cross-validation ----------------------------─")
    cv = StratifiedKFold(n_splits=5, shuffle=True, random_state=SEED)

    scores = cross_validate(
        pipe, X_train, y_train,
        cv=cv,
        scoring={
            'balanced_acc': 'balanced_accuracy',
            'f1_macro':     'f1_macro',
            # Per-class recall via make_scorer
            'recall_good':  'recall_micro',   # approximation; detailed in evaluate.py
        },
        return_train_score=True,
        n_jobs=-1,
    )

    for metric in ['balanced_acc', 'f1_macro']:
        val_scores = scores[f'test_{metric}']
        print(f"  {metric:<18} val: {val_scores.mean():.4f} ± {val_scores.std():.4f}")

    return scores


# ══════════════════════════════════════════════════════════════════════════════
# 4. Light hyperparameter tuning
# Grid is intentionally small — the priority is interpretability and recall
# on the at_risk class, not squeezing out the last 0.5% of macro-F1.
# ══════════════════════════════════════════════════════════════════════════════

PARAM_GRID = {
    'clf__n_estimators':   [200, 400],
    'clf__max_depth':      [None, 20, 35],
    'clf__min_samples_leaf': [1, 2, 4],
    'clf__max_features':   ['sqrt', 0.6],
}

def tune(pipe, X_train, y_train):
    print("\n-- Grid search (5-fold, scoring=f1_macro) ----------------------─")
    cv = StratifiedKFold(n_splits=5, shuffle=True, random_state=SEED)

    gs = GridSearchCV(
        pipe,
        PARAM_GRID,
        cv=cv,
        scoring='f1_macro',
        refit=True,
        n_jobs=-1,
        verbose=1,
    )

    t0 = time.time()
    gs.fit(X_train, y_train)
    elapsed = time.time() - t0

    print(f"\nGrid search done in {elapsed:.1f}s")
    print(f"Best params : {gs.best_params_}")
    print(f"Best CV F1  : {gs.best_score_:.4f}")
    return gs.best_estimator_, gs.best_params_, gs.best_score_


# ══════════════════════════════════════════════════════════════════════════════
# 5. Final evaluation on hold-out test set
# ══════════════════════════════════════════════════════════════════════════════

def evaluate_on_test(model, X_test, y_test):
    print("\n-- Hold-out test set evaluation --------------------------------─")
    y_pred = model.predict(X_test)

    report = classification_report(
        y_test, y_pred,
        target_names=[LABEL_INV[i] for i in sorted(LABEL_INV)],
        digits=3,
    )
    bal_acc = balanced_accuracy_score(y_test, y_pred)

    print(report)
    print(f"Balanced accuracy: {bal_acc:.4f}")

    # Surface at_risk recall explicitly — our primary metric
    from sklearn.metrics import recall_score
    at_risk_recall = recall_score(y_test, y_pred, labels=[2], average=None)[0]
    print(f"\n* at_risk recall (primary metric): {at_risk_recall:.4f}")
    if at_risk_recall >= 0.80:
        print("  [OK] Meets target (≥ 0.80)")
    else:
        print("  [WARN]  Below target — consider threshold tuning in evaluate.py")

    return report, bal_acc, float(at_risk_recall)


# ══════════════════════════════════════════════════════════════════════════════
# 6. Save model + metadata
# ══════════════════════════════════════════════════════════════════════════════

def save(model, best_params, best_cv_score, bal_acc, at_risk_recall):
    joblib.dump(model, 'model.pkl')
    print("\nSaved model.pkl")

    rf_params = model.named_steps['clf'].get_params()
    meta = {
        'model_type':       'RandomForestClassifier',
        'data':             'synthetic (mock_patients.csv)',
        'n_train':          None,   # filled below
        'features':         FEATURE_COLS,
        'label_map':        LABEL_MAP,
        'class_weight':     'balanced',
        'best_params':      {k.replace('clf__', ''): v
                             for k, v in best_params.items()},
        'cv_f1_macro':      round(best_cv_score, 4),
        'test_balanced_acc': round(bal_acc, 4),
        'test_at_risk_recall': round(at_risk_recall, 4),
        'primary_metric_met': at_risk_recall >= 0.80,
        'seed':             SEED,
        'note': (
            'Trained on SYNTHETIC data. '
            'Not clinically validated. '
            'For demonstration purposes only.'
        ),
    }

    with open('model_meta.json', 'w') as f:
        json.dump(meta, f, indent=2, default=str)
    print("Saved model_meta.json")
    return meta


# ══════════════════════════════════════════════════════════════════════════════
# Main
# ══════════════════════════════════════════════════════════════════════════════

def main():
    print("=" * 60)
    print("CareHub Adherence Risk Classifier — Training")
    print("Data: SYNTHETIC  |  Not clinically validated")
    print("=" * 60)

    X_train, X_test, y_train, y_test = load_splits()

    # Step 1: baseline cross-validation
    baseline = build_baseline()
    cross_validate_baseline(baseline, X_train, y_train)

    # Step 2: light grid search
    best_model, best_params, best_cv_score = tune(baseline, X_train, y_train)

    # Step 3: evaluate on hold-out test set
    report, bal_acc, at_risk_recall = evaluate_on_test(best_model, X_test, y_test)

    # Step 4: save
    meta = save(best_model, best_params, best_cv_score, bal_acc, at_risk_recall)
    meta['n_train'] = len(X_train)

    print("\n" + "=" * 60)
    print("Training complete.")
    print(f"  model.pkl          — RandomForest pipeline")
    print(f"  model_meta.json    — reproducibility log")
    print(f"  CV F1 (macro):     {best_cv_score:.4f}")
    print(f"  Test balanced acc: {bal_acc:.4f}")
    print(f"  at_risk recall:    {at_risk_recall:.4f}  "
          f"{'[OK]' if at_risk_recall >= 0.80 else '[WARN]'}")
    print("=" * 60)


if __name__ == '__main__':
    main()
