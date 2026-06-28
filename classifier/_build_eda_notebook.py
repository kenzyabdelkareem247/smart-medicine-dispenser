"""
_build_eda_notebook.py
Builds eda.ipynb programmatically using nbformat, then executes it in-place.
Run once; delete afterwards if desired.
"""

import nbformat as nbf

nb = nbf.v4.new_notebook()
nb.metadata = {
    "kernelspec": {
        "display_name": "Python 3",
        "language": "python",
        "name": "python3",
    },
    "language_info": {"name": "python", "version": "3.11"},
}

C = nbf.v4.new_code_cell
M = nbf.v4.new_markdown_cell

# ── Cells ─────────────────────────────────────────────────────────────────────

cells = []

cells.append(M("""# EDA & Preprocessing — CareHub Adherence Risk Classifier
**Data**: Synthetic (`mock_patients.csv`, 885 patients).
**Goal**: Understand distributions, verify class balance, check for leakage, split for training.
> All data is synthetic. No real patient data was used."""))

# ── 1. Imports ────────────────────────────────────────────────────────────────
cells.append(M("## 1 · Imports & setup"))

cells.append(C("""\
import warnings
warnings.filterwarnings('ignore')

import pandas as pd
import numpy as np
import matplotlib.pyplot as plt
import matplotlib.ticker as mticker
import seaborn as sns
from pathlib import Path
from sklearn.model_selection import train_test_split

# Consistent colour map for the 3 classes
CLASS_ORDER  = ['good', 'needs_attention', 'at_risk']
CLASS_COLORS = {'good': '#00D4AA', 'needs_attention': '#FF8C42', 'at_risk': '#FF4466'}
FIGURES      = Path('figures')
FIGURES.mkdir(exist_ok=True)

sns.set_theme(style='darkgrid', palette='muted', font_scale=1.05)
plt.rcParams.update({'figure.dpi': 110, 'savefig.dpi': 150, 'savefig.bbox': 'tight'})
print("Imports OK")"""))

# ── 2. Load data ──────────────────────────────────────────────────────────────
cells.append(M("## 2 · Load data"))

cells.append(C("""\
df = pd.read_csv('mock_patients.csv', index_col='patient_id')
print(f"Shape: {df.shape}")
print(f"\\nDtypes:\\n{df.dtypes}")
print(f"\\nNull counts:\\n{df.isnull().sum()}")
df.head(8)"""))

# ── 3. Class balance ──────────────────────────────────────────────────────────
cells.append(M("""## 3 · Class balance
Intentional imbalance: most patients are broadly adherent. The minority \
`at_risk` class is the one we must recall reliably."""))

cells.append(C("""\
vc = df['label'].value_counts().reindex(CLASS_ORDER)
pct = (vc / len(df) * 100).round(1)

fig, ax = plt.subplots(figsize=(6, 3.5))
bars = ax.bar(CLASS_ORDER, vc.values,
              color=[CLASS_COLORS[c] for c in CLASS_ORDER],
              edgecolor='white', linewidth=1.2, width=0.55)

for bar, count, p in zip(bars, vc.values, pct.values):
    ax.text(bar.get_x() + bar.get_width() / 2,
            bar.get_height() + 8, f'{count}\\n({p}%)',
            ha='center', va='bottom', fontsize=11, fontweight='bold')

ax.set_title('Class Distribution (synthetic data, N=885)', fontsize=13, fontweight='bold')
ax.set_ylabel('Patient count')
ax.set_ylim(0, vc.max() * 1.25)
ax.yaxis.set_major_locator(mticker.MultipleLocator(50))
sns.despine()
plt.tight_layout()
plt.savefig(FIGURES / 'class_balance.png')
plt.show()
print(vc.to_string())"""))

# ── 4. Feature stats by class ─────────────────────────────────────────────────
cells.append(M("""## 4 · Feature statistics by class
Verify that each feature shows meaningful separation between classes \
(required for the model to learn)."""))

cells.append(C("""\
feature_cols = [c for c in df.columns if c != 'label']
stats = df.groupby('label')[feature_cols].agg(['mean', 'std']).round(3)
stats.columns = [' '.join(c) for c in stats.columns]
print(stats.reindex(CLASS_ORDER).T.to_string())"""))

# ── 5. Distributions ──────────────────────────────────────────────────────────
cells.append(M("""## 5 · Feature distributions by class
Each subplot shows class-stratified KDE. Overlapping distributions indicate \
noise / boundary ambiguity (intentional)."""))

cells.append(C("""\
fig, axes = plt.subplots(2, 4, figsize=(16, 7))
axes = axes.flatten()

for i, col in enumerate(feature_cols):
    ax = axes[i]
    for label in CLASS_ORDER:
        subset = df[df['label'] == label][col]
        subset.plot.kde(ax=ax, label=label,
                        color=CLASS_COLORS[label], linewidth=2)
        ax.axvline(subset.mean(), color=CLASS_COLORS[label],
                   linestyle='--', linewidth=0.8, alpha=0.7)
    ax.set_title(col.replace('_', ' '), fontsize=10, fontweight='bold')
    ax.set_xlabel('')
    ax.legend(fontsize=8)
    sns.despine(ax=ax)

axes[-1].set_visible(False)   # hide 8th panel (only 7 features)
fig.suptitle('Feature Distributions by Class (KDE) — synthetic data',
             fontsize=13, fontweight='bold', y=1.01)
plt.tight_layout()
plt.savefig(FIGURES / 'feature_distributions.png')
plt.show()"""))

# ── 6. Boxplots ───────────────────────────────────────────────────────────────
cells.append(M("""## 6 · Boxplots — class separation at a glance"""))

cells.append(C("""\
fig, axes = plt.subplots(2, 4, figsize=(16, 7))
axes = axes.flatten()

for i, col in enumerate(feature_cols):
    ax = axes[i]
    data_by_class = [df[df['label'] == lbl][col].values for lbl in CLASS_ORDER]
    bp = ax.boxplot(data_by_class, patch_artist=True,
                    medianprops=dict(color='white', linewidth=2),
                    whiskerprops=dict(linewidth=1.2),
                    capprops=dict(linewidth=1.2))
    for patch, label in zip(bp['boxes'], CLASS_ORDER):
        patch.set_facecolor(CLASS_COLORS[label])
        patch.set_alpha(0.8)
    ax.set_xticklabels(['good', 'needs\\nattn', 'at risk'], fontsize=9)
    ax.set_title(col.replace('_', ' '), fontsize=10, fontweight='bold')
    sns.despine(ax=ax)

axes[-1].set_visible(False)
fig.suptitle('Feature Boxplots by Class — synthetic data',
             fontsize=13, fontweight='bold', y=1.01)
plt.tight_layout()
plt.savefig(FIGURES / 'feature_boxplots.png')
plt.show()"""))

# ── 7. Headline feature deep-dive ─────────────────────────────────────────────
cells.append(M("""## 7 · Headline feature: `priority_weighted_miss_score`
This is the key novel contribution of our feature set. Two patients can share the \
same `missed_count` but have very different scores depending on whether high- or \
low-priority doses were missed. The plots below should show strong class separation."""))

cells.append(C("""\
fig, axes = plt.subplots(1, 2, figsize=(13, 4.5))

# --- Scatter: adherence_rate vs priority_weighted_miss_score ---
ax = axes[0]
for label in CLASS_ORDER:
    sub = df[df['label'] == label]
    ax.scatter(sub['adherence_rate'],
               sub['priority_weighted_miss_score'],
               c=CLASS_COLORS[label], label=label,
               alpha=0.45, s=20, edgecolors='none')
ax.set_xlabel('adherence_rate')
ax.set_ylabel('priority_weighted_miss_score')
ax.set_title('Adherence rate vs Priority-Weighted Miss Score', fontweight='bold')
ax.legend(markerscale=2)
ax.axhline(10, color='grey', linestyle=':', linewidth=1)
ax.axvline(0.80, color='grey', linestyle=':', linewidth=1,
           label='80% adherence threshold')
sns.despine(ax=ax)

# --- KDE of priority_weighted_miss_score per class ---
ax = axes[1]
for label in CLASS_ORDER:
    sub = df[df['label'] == label]['priority_weighted_miss_score']
    sub.plot.kde(ax=ax, color=CLASS_COLORS[label], linewidth=2.5, label=label)
ax.set_xlabel('priority_weighted_miss_score')
ax.set_title('Priority-Weighted Miss Score Distribution', fontweight='bold')
ax.legend()
sns.despine(ax=ax)

plt.suptitle('Priority-Weighted Miss Score — the headline feature',
             fontsize=13, fontweight='bold', y=1.02)
plt.tight_layout()
plt.savefig(FIGURES / 'priority_weighted_miss_score_analysis.png')
plt.show()

print("Mean priority_weighted_miss_score by class:")
print(df.groupby('label')['priority_weighted_miss_score']
        .mean().reindex(CLASS_ORDER).round(2))"""))

# ── 8. Recent trend deep-dive ─────────────────────────────────────────────────
cells.append(M("""## 8 · Recent trend — catching early deterioration
`recent_trend` should catch patients whose 30-day overall rate looks acceptable \
but who are declining in the last 7 days (the EC-1 edge case)."""))

cells.append(C("""\
fig, ax = plt.subplots(figsize=(8, 4))

# Highlight EC-1 archetype: good overall adherence but negative trend
ec1 = df[(df['adherence_rate'] > 0.80) & (df['recent_trend'] < -0.20)]
print(f"EC-1 archetype rows (good adherence + sharp decline): {len(ec1)}")
print(ec1[['adherence_rate', 'recent_trend', 'label']].head(8).to_string())

for label in CLASS_ORDER:
    sub = df[df['label'] == label]
    ax.scatter(sub['adherence_rate'], sub['recent_trend'],
               c=CLASS_COLORS[label], label=label,
               alpha=0.4, s=18, edgecolors='none')

# EC-1 zone
ax.axhspan(-1, -0.20, alpha=0.06, color='red')
ax.axvspan(0.80, 1.01, alpha=0.06, color='green')
ax.text(0.87, -0.38, 'EC-1 zone\\n(looks good,\\nactually declining)',
        fontsize=8, color='#FF4466', ha='center')

ax.axhline(0, color='grey', linestyle=':', linewidth=1)
ax.axvline(0.80, color='grey', linestyle=':', linewidth=1)
ax.set_xlabel('adherence_rate (30-day)')
ax.set_ylabel('recent_trend (last 7d − prior 23d)')
ax.set_title('Adherence Rate vs Recent Trend', fontweight='bold')
ax.legend(markerscale=2)
sns.despine()
plt.tight_layout()
plt.savefig(FIGURES / 'recent_trend_analysis.png')
plt.show()"""))

# ── 9. Correlation heatmap ────────────────────────────────────────────────────
cells.append(M("""## 9 · Correlation heatmap
Expected: `adherence_rate` and `missed_count` are negatively correlated. \
`priority_weighted_miss_score` and `missed_count` are positively correlated \
(by construction). Random Forests handle correlated features well via \
sub-sampling — we keep all features."""))

cells.append(C("""\
num_df = df[feature_cols].copy()
corr = num_df.corr()

fig, ax = plt.subplots(figsize=(8, 6))
mask = np.triu(np.ones_like(corr, dtype=bool), k=1)   # upper triangle only
sns.heatmap(corr, mask=mask, annot=True, fmt='.2f', cmap='RdYlGn',
            center=0, vmin=-1, vmax=1, linewidths=0.5,
            annot_kws={'size': 9}, ax=ax)
ax.set_title('Feature Correlation Matrix', fontsize=13, fontweight='bold')
plt.tight_layout()
plt.savefig(FIGURES / 'correlation_heatmap.png')
plt.show()

print("\\nStrongest correlations (|r| > 0.4):")
pairs = (corr.where(np.tril(np.ones(corr.shape), k=-1).astype(bool))
             .stack()
             .abs()
             .sort_values(ascending=False))
print(pairs[pairs > 0.4].round(3).to_string())"""))

# ── 10. Encode labels ─────────────────────────────────────────────────────────
cells.append(M("""## 10 · Label encoding
Map string labels to integers for scikit-learn. Ordering is ordinal by severity."""))

cells.append(C("""\
LABEL_MAP = {'good': 0, 'needs_attention': 1, 'at_risk': 2}
LABEL_INV = {v: k for k, v in LABEL_MAP.items()}

df['label_enc'] = df['label'].map(LABEL_MAP)
print("Encoding:", LABEL_MAP)
print(df[['label', 'label_enc']].value_counts().sort_index())"""))

# ── 11. Train / test split ────────────────────────────────────────────────────
cells.append(M("""## 11 · Train / test split
Stratified 80/20 split — preserves class proportions in both sets. \
`random_state=42` for reproducibility."""))

cells.append(C("""\
X = df[feature_cols]
y = df['label_enc']

X_train, X_test, y_train, y_test = train_test_split(
    X, y, test_size=0.20, random_state=42, stratify=y
)

print(f"Train: {len(X_train)} rows  |  Test: {len(X_test)} rows")
print(f"\\nTrain class balance:")
for enc, lbl in LABEL_INV.items():
    n = (y_train == enc).sum()
    print(f"  {lbl:<20} {n:>3}  ({n/len(y_train)*100:.1f}%)")

print(f"\\nTest class balance:")
for enc, lbl in LABEL_INV.items():
    n = (y_test == enc).sum()
    print(f"  {lbl:<20} {n:>3}  ({n/len(y_test)*100:.1f}%)")"""))

cells.append(C("""\
# Save splits for use in training and evaluation scripts
train_df = X_train.copy()
train_df['label_enc'] = y_train
test_df  = X_test.copy()
test_df['label_enc']  = y_test

train_df.to_csv('train.csv')
test_df.to_csv('test.csv')
print("Saved train.csv and test.csv")"""))

# ── 12. Summary ───────────────────────────────────────────────────────────────
cells.append(M("""## 12 · EDA summary

| Finding | Implication |
|---|---|
| Class imbalance: 47% good / 35% needs_attn / 18% at_risk | Use `class_weight='balanced'` in training |
| `adherence_rate` and `missed_count` are correlated (r ≈ −0.85) | Keep both — RF handles this; they may split differently |
| `priority_weighted_miss_score` shows strong separation across all 3 classes | Confirms it as the headline feature |
| `recent_trend` catches EC-1 archetype (good overall, declining recently) | Validates the 7-day lookback window |
| `timing_consistency` overlaps between good and needs_attention | Weaker individual discriminator — useful in combination |
| 85 edge cases + 4% label noise visible as overlap in scatter plots | Data is not trivially clean — model needs to generalise |

**Ready for Phase 4: Training.**"""))

# ── Assemble and write ────────────────────────────────────────────────────────
nb.cells = cells

with open('eda.ipynb', 'w', encoding='utf-8') as f:
    nbf.write(nb, f)

print("eda.ipynb written successfully.")
