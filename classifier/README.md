# CareHub — Adherence Risk Classifier

Decision-support tool for the Smart Medicine Dispenser (CareHub) graduation project.
Trains a Random Forest on synthetic patient data to flag adherence risk for caregivers.

## What this is NOT
- Not a medical diagnosis.
- Not a replacement for clinical judgement.
- All data used for training and demo is **synthetic**.

## Folder structure

```
classifier/
├── figures/                   # saved evaluation plots
├── .env.example               # copy to .env, fill Firebase credentials
├── requirements.txt
├── README.md
├── PROBLEM.md                 # problem framing & success metric
├── FEATURES.md                # feature definitions (Phase 1)
├── generate_mock_data.py      # synthetic dataset generator (Phase 2)
├── mock_patients.csv          # generated dataset (Phase 2)
├── eda.ipynb                  # exploratory analysis (Phase 3)
├── train_model.py             # training script (Phase 4)
├── model.pkl                  # saved Random Forest (Phase 4)
├── evaluate.py                # evaluation & plots (Phase 5)
└── app.py                     # Streamlit demo interface (Phase 5.5)
```

## Quickstart

```bash
# 1. Create and activate virtual environment
python -m venv venv
# Windows:
venv\Scripts\activate
# macOS/Linux:
source venv/bin/activate

# 2. Install dependencies
pip install -r requirements.txt

# 3. Copy and fill credentials
copy .env.example .env   # then edit .env

# 4. Generate synthetic data
python generate_mock_data.py

# 5. Train the model
python train_model.py

# 6. Evaluate
python evaluate.py

# 7. Run the Streamlit demo
streamlit run app.py
```

## Success metric
Macro-averaged F1, with **special focus on recall for the "at_risk" class**.
A missed at-risk patient is more costly than a false alarm.
See PROBLEM.md for full framing.
