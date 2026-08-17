# Lamness_Detection
# Automated Dairy Cattle Lameness Detection & Early-Warning Multi-Sensor Risk Engine

An R-based diagnostic pipeline that fuses simulated overhead 3D computer-vision gait data with leg-pedometer resting behavior to detect clinical lameness in dairy cattle, using multivariate logistic regression and ROC-based threshold optimization.

**Author:** Hafiz Haseeb Mehmood — Department of Clinical Sciences, University of Veterinary & Animal Sciences, Lahore (Sub-campus Jhang)

---

## Overview

Manual visual locomotion scoring (VLS) is the traditional method for detecting lameness in dairy herds, but it is labor-intensive, subjective, and typically only catches lameness after clinical symptoms are already severe. Relying on a single automated sensor (e.g., gait cameras alone) can also lead to false alarms or missed subtle changes.

This project builds and evaluates a **multi-sensor early-warning risk engine** that combines:
- **Camera gait asymmetry score** (overhead 3D computer vision)
- **Daily lying/resting time** (leg-mounted pedometer)

into a single multivariate logistic regression model that outputs a per-cow lameness probability and an automated drafting decision (flag for hoof inspection vs. pass).

The pipeline was validated on a self-generated, programmatically simulated dataset (n = 150 cows: 106 healthy, 44 clinically lame) built to reflect realistic physiological distributions, and is intended as a proof-of-concept prior to live farm deployment.

## Key Results

| Metric | Value |
| Inter-rater agreement (Weighted Kappa, visual vs. camera VLS) | κ = 0.945 |
| Single-sensor AUC (camera asymmetry only) | 0.977 |
| Multi-sensor AUC (combined model) | 0.980 |
| DeLong's test (single vs. multi-sensor AUC) | D = -2.845, p = 0.463 |
| Optimal cutoff (Youden's Index) | P = 0.1674 |
| Sensitivity | 100% (95% CI: 91.8–100%) |
| Specificity | 87.7% (95% CI: 79.9–93.3%) |
| Positive Predictive Value (PPV) | 77.2% (95% CI: 64.2–87.3%) |
| Negative Predictive Value (NPV) | 100% (95% CI: 96.1–100%) |
| Model fit | Null deviance 181.53 (df=149) → Residual deviance 52.91 (df=147), AIC = 58.91 |

The combined multi-sensor model achieved zero false negatives, meaning every clinically lame cow in the dataset was correctly flagged for inspection.

## Repository Contents

```
.
├── Clean_Code.R                                 # Full analysis pipeline (data generation → modeling → figures)
├── dairy_dataset.csv                            # Simulated dual-sensor dataset (150 cows)
├── 1st_Project_lamness_detection.docx           # Full project write-up / report
├── Figure1_Heatmap.tiff                         # Visual vs. camera VLS agreement heatmap (Weighted Kappa)
├── Figure2_Camera_Asymmetry_Distribution.tiff   # Density plot of gait asymmetry by clinical status
├── Figure3__Matrix.tiff                         # 2x2 diagnostic confusion matrix
├── Figure4_OR.tiff                              # Forest plot of odds ratios (logistic regression)
└── Figure5_Comparison.tiff                      # ROC curve comparison (single-sensor vs. multi-sensor)
```

## Dataset

`dairy_dataset.csv` — 150 rows, one per cow. Self-generated to model realistic physiological distributions across healthy and clinically lame animals.

| Column | Description |
|---|---|
| `cow_id` | Unique animal identifier |
| `visual_vls` | Visual Locomotion Score, 1–5 (manual expert rating) |
| `camera_vls` | Camera-derived locomotion score, 1–5 |
| `camera_asymmetry_score` | Continuous gait asymmetry index from overhead 3D vision |
| `sensor_lying_time_min` | Daily resting/lying time in minutes (leg pedometer) |
| `gold_standard_lame` | Binary ground-truth label (1 = clinically lame, VLS ≥ 3; 0 = healthy) |
| `lame_status` | Human-readable label for `gold_standard_lame` |
| `predicted_prob` | Model-predicted probability of lameness (logistic regression output) |
| `predicted_lame` | Binary drafting decision at the optimized cutoff |

## Methodology

1. **Data generation** — Simulate visual VLS, camera VLS (VLS + noise), camera asymmetry score, and pedometer lying time with realistic distributions; derive the gold-standard label from visual VLS.
2. **Inter-rater reliability** — Cohen's squared-weighted Kappa between visual and camera VLS, visualized as an agreement heatmap.
3. **Multivariate logistic regression** — `gold_standard_lame ~ camera_asymmetry_score + sensor_lying_time_min` fit via `glm()` (binomial/logit link); odds ratios and 95% CIs extracted with `broom::tidy()`.
4. **ROC / AUC analysis** — Single-sensor (camera only) vs. multi-sensor (combined model) ROC curves compared using DeLong's paired test (`pROC`).
5. **Threshold optimization** — Optimal probability cutoff selected via Youden's Index (J = Sensitivity + Specificity − 1).
6. **Diagnostic evaluation** — 2×2 contingency table and full diagnostic performance metrics (`epiR::epi.tests`): sensitivity, specificity, PPV, NPV.
7. **Visualization** — Publication-quality figures generated with `ggplot2` / `ggrepel`, exported as 600 dpi TIFFs.

## Requirements

- R (≥ 4.0 recommended)
- R packages:
  - `irr` — weighted Kappa
  - `pROC` — ROC curves, AUC, DeLong's test, Youden cutoff
  - `epiR` — diagnostic test performance metrics
  - `tidyverse` — data wrangling
  - `broom` — tidy model output / odds ratios
  - `ggplot2`, `ggrepel` — visualization
  - `caTools`

## Usage

```r
# Clone the repo, then from the project directory in R/RStudio:
source("Clean_Code.R")
```

Running the script will:
1. Generate/load `dairy_dataset.csv`
2. Fit the Kappa agreement analysis and logistic regression model
3. Print model summary, odds ratios, ROC/AUC comparison, and diagnostic metrics to the console
4. Export five 600 dpi TIFF figures (heatmap, density plot, odds ratio forest plot, ROC comparison, confusion matrix) to the working directory
5. Save the final predictions to `dairy_dataset_final_predictions.csv`

## Figures

- **Figure 1 — Heatmap:** Agreement matrix between visual and camera locomotion scores (κ = 0.945).
- **Figure 2 — Camera Asymmetry Distribution:** Density distribution of the gait asymmetry index by clinical status, with the diagnostic cutoff marked.
- **Figure 3 — Matrix:** 2×2 confusion matrix comparing model predictions against the gold standard.
- **Figure 4 — OR:** Forest plot of odds ratios (with 95% CIs) for each predictor in the logistic regression model.
- **Figure 5 — Comparison:** ROC curve comparison between the single-sensor (camera-only) and multi-sensor (combined) models.

## Limitations & Future Work

- The current dataset is **self-generated/simulated**, not field-collected — results demonstrate proof-of-concept viability rather than real-world performance.
- Future work should validate the framework on live, multi-center field trials across housing systems (free-stall, pasture-based).
- Planned extensions include non-linear ML approaches (Random Forests, XGBoost, LSTMs) for sequential behavioral patterns, on-device/edge deployment for real-time drafting-gate control, and recalibrating the target toward sub-clinical mobility changes (VLS ≥ 2) for earlier intervention.

## Citation

If you use this work, please cite the accompanying report: *Automated Dairy Cattle Lameness Detection & Early-Warning Multi-Sensor Risk Engine*, Hafiz Haseeb Mehmood, Department of Clinical Sciences, University of Veterinary & Animal Sciences, Lahore.
