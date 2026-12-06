# Phase 3, step 3.3 — Bai and Ng (2021)

**Date:** 6 November 2026. **Script:** `R/phase3_estimation/15_bai_ng.R`. **Choices:** `docs/pre_registered_choices.md`,
sections 1, 2 and 7 (section 7 approved with PR #28). Design document v2.15, Sec. 9.4, 9.5, 9.9.

**This report gives only the numbers, without interpretation**: the reading is done jointly once all
the methods are available.

Specification: division controls (325 series, `deseas` file), k = 2. Tall block: controls only,
January 2005 – December 2025 (252 months); wide block: controls + Croatia, January 2005 –
December 2022 (216 months). Post period January 2023 – December 2025 (36 months). The three CV choices: Croatia
treated like the controls in the wide PCA (then in percentage points), January 2017 of `CP111` as a missing
cell, intercept with Croatian pre-period residual of mean zero. **Main: tall-wide with re-estimation (a single
iteration); alongside, plain tall-wide.** `TOTAL` std (main) and nostd (comparison). θₜ =
observed − counterfactual, in percentage points per month. **The cumulative effect is not computed**; no
month-by-month intervals.

Variance of the average effect (section 7.2): V = (1/T₀) c̄′Q⁻¹ΦQ⁻¹c̄ + (1/T₁) Ω_ε, c_t = (1, F_t′)′ in the basis
of the counterfactual of each version, Q and Φ (Newey–West of c_t ε̂_t) on the 216 pre-period months, Ω_ε HAC long-run
variance of the Croatian pre-period residuals; Bartlett, L = 4, no degrees-of-freedom correction.

Output: `output/phase3_estimation/bai_ng_monthly.csv` (θₜ), `bai_ng_summary.csv` (average effect, January
2023, robustness), `bai_ng_rotation.csv`, `checks_15_bai_ng.txt`.

## 1. Checks before the estimates

| Check | Outcome |
|---|---|
| **A. Fake date** (end of the pre-period in December 2019, data as at CV origin 61): `BaiNg_tw` and `BaiNg_reest` forecasts against `cv_forecasts.rds` | maximum difference 1.4e-15 (`TOTAL` and `CP111`, std and nostd): **OK** |
| A. Fake date: group-projection variant (k = 14) against the CV PCR (k = 14) | difference 0: **OK** |
| **B. Croatian data after December 2022 replaced by random numbers**: tall-wide, re-estimation and projection counterfactuals and variance of the average effect | difference 0 (`TOTAL` and `CP111`, std and nostd): **OK** |
| **C. Projection (divisions, k = 2) = Bai and Wang pre of step 3.1**: recomputed with OLS | maximum difference 6.7e-16: **OK** |
| C. Against `bai_wang_monthly.csv` (`TOTAL`, 36 months, 6 decimals) and `bai_wang_summary.csv` (`CP111`, January 2023, 4 decimals) | 4.6e-7 and 4.3e-5 (rounding of the files): **OK** |
| D. Counterfactual = c_t′ coefficients in the basis of each version | 2.2e-16: **OK** |
| E. ρ₁, ρ₂, R² against `rho_diagnostics.csv` (step 3.0, 4 decimals) | 4.2e-5: **OK** |
| F. (1/T₀) c̄′Q⁻¹ΦQ⁻¹c̄ = HAC sandwich of the coefficients on (1, F_t) in the pre-period; mean of the Croatian pre-period residuals | 6.5e-19; 8.7e-18: **OK** |
| G. Group projection (k = 14) = PCR (OLS on intercept and 14 factors, pre-period), actual estimate | 1.6e-15: **OK** |

## 2. Rotation (step 3.0, recomputed)

| Series | Version | ρ₁ | ρ₂ | R² factor 1 | R² factor 2 |
|---|---|---|---|---|---|
| **`TOTAL`** | **std** | **0.999** | **0.998** | **0.975** | **0.973** |
| `TOTAL` | nostd | 0.999 | 0.992 | 0.991 | 0.979 |
| `CP111` | std | 0.999 | 0.998 | 0.973 | 0.971 |
| `CP111` | nostd | 0.999 | 0.992 | 0.991 | 0.978 |

## 3. Average effect over the 36 months (`TOTAL`)

95% interval with the normal (± 1.96 standard errors); two-sided p-value.

| Version | Method | Estimate | Standard error | 95% CI | z | p-value | Loading term | Noise term |
|---|---|---|---|---|---|---|---|---|
| **std** | **re-estimation** | **0.113** | **0.047** | **[0.021; 0.205]** | **2.42** | **0.016** | 0.00072 | 0.00148 |
| std | tall-wide | 0.115 | 0.048 | [0.020; 0.209] | 2.38 | 0.017 | 0.00077 | 0.00155 |
| nostd | re-estimation | 0.198 | 0.109 | [−0.016; 0.412] | 1.81 | 0.070 | 0.00171 | 0.01024 |
| nostd | tall-wide | 0.197 | 0.109 | [−0.017; 0.411] | 1.80 | 0.071 | 0.00170 | 0.01024 |

Noise term = Ω_ε / 36. Ω_ε (long-run variance of the Croatian pre-period residuals) and, in
brackets, the simple variance σ̂² of the same residuals: std re-estimation 0.0532 (0.0653), std tall-wide
0.0560 (0.0681), nostd re-estimation 0.368 (0.144), nostd tall-wide 0.369 (0.144).

## 4. January 2023: descriptive comparison only (no test)

Observed − counterfactual in January 2023, percentage points. Projection = Bai and Wang pre (check C).

| Series | Version | Observed | Counterfactual re-estimation | Effect re-estimation | Counterfactual tall-wide | Effect tall-wide | Effect projection |
|---|---|---|---|---|---|---|---|
| `TOTAL` | std | 0.406 | 0.821 | −0.416 | 0.809 | −0.403 | −0.409 |
| `TOTAL` | nostd | 0.406 | −0.038 | 0.444 | −0.036 | 0.441 | 0.443 |
| `CP111` | std | 3.090 | 1.203 | 1.888 | 1.170 | 1.921 | 1.901 |
| `CP111` | nostd | 3.090 | 0.057 | 3.033 | 0.067 | 3.023 | 3.034 |

## 5. Robustness in the appendix (`TOTAL`, point estimates only)

No standard errors or intervals: only sign and order of magnitude are read (`pre_registered_choices.md`,
section 1).

| Version | Groups, k = 3, re-estimation | Groups, k = 3, tall-wide | Groups, k = 14, projection | PCR, groups, k = 14 |
|---|---|---|---|---|
| std | 0.010 | 0.013 | 0.222 | 0.222 |
| nostd | 0.193 | 0.193 | 0.219 | 0.219 |

Average effect over the 36 months. The group projection with k = 14 coincides with the PCR (maximum difference
1.6e-15 on the counterfactual). Group rotation with k = 3: std ρ₁ = 0.999, ρ₂ = 0.971, R² per factor
0.957 / 0.778 / 0.887; nostd ρ₁ = 0.999, ρ₂ = 0.997, R² 0.949 / 0.896 / 0.991 (`bai_ng_rotation.csv`).

## 6. θₜ month by month (`TOTAL`)

Values with more digits in `bai_ng_monthly.csv`.

### std version

| Month | Observed | Counterfactual re-estimation | θₜ re-estimation | Counterfactual tall-wide | θₜ tall-wide |
|---|---|---|---|---|---|
| 2023-01 | 0.406 | 0.821 | −0.416 | 0.809 | −0.403 |
| 2023-02 | 0.183 | 0.592 | −0.409 | 0.582 | −0.399 |
| 2023-03 | 0.193 | 0.270 | −0.078 | 0.264 | −0.071 |
| 2023-04 | 0.426 | 0.229 | 0.197 | 0.225 | 0.201 |
| 2023-05 | 0.263 | −0.073 | 0.337 | −0.075 | 0.338 |
| 2023-06 | 1.114 | 0.155 | 0.959 | 0.152 | 0.962 |
| 2023-07 | 0.801 | 0.193 | 0.608 | 0.190 | 0.611 |
| 2023-08 | 0.479 | 0.321 | 0.158 | 0.320 | 0.160 |
| 2023-09 | −0.613 | 0.149 | −0.762 | 0.148 | −0.761 |
| 2023-10 | 0.116 | −0.088 | 0.203 | −0.087 | 0.203 |
| 2023-11 | −0.265 | −0.230 | −0.034 | −0.228 | −0.036 |
| 2023-12 | 0.014 | −0.074 | 0.088 | −0.073 | 0.087 |
| 2024-01 | −0.143 | 0.101 | −0.244 | 0.098 | −0.241 |
| 2024-02 | 0.203 | 0.212 | −0.009 | 0.211 | −0.008 |
| 2024-03 | 0.250 | −0.090 | 0.339 | −0.089 | 0.338 |
| 2024-04 | 0.279 | 0.098 | 0.181 | 0.096 | 0.183 |
| 2024-05 | −0.097 | −0.111 | 0.014 | −0.110 | 0.013 |
| 2024-06 | 0.291 | −0.089 | 0.380 | −0.089 | 0.380 |
| 2024-07 | 0.681 | 0.300 | 0.381 | 0.297 | 0.384 |
| 2024-08 | 0.103 | −0.085 | 0.188 | −0.084 | 0.188 |
| 2024-09 | −0.511 | −0.253 | −0.258 | −0.252 | −0.259 |
| 2024-10 | 0.591 | 0.124 | 0.467 | 0.123 | 0.469 |
| 2024-11 | 0.162 | −0.029 | 0.192 | −0.029 | 0.191 |
| 2024-12 | 0.498 | 0.141 | 0.357 | 0.141 | 0.358 |
| 2025-01 | 0.382 | 0.366 | 0.016 | 0.362 | 0.021 |
| 2025-02 | −0.088 | 0.071 | −0.159 | 0.070 | −0.158 |
| 2025-03 | −0.208 | −0.190 | −0.018 | −0.190 | −0.018 |
| 2025-04 | −0.005 | −0.008 | 0.003 | −0.008 | 0.004 |
| 2025-05 | 0.238 | −0.157 | 0.395 | −0.157 | 0.395 |
| 2025-06 | 0.308 | 0.126 | 0.182 | 0.124 | 0.184 |
| 2025-07 | 0.876 | 0.262 | 0.615 | 0.258 | 0.619 |
| 2025-08 | 0.197 | 0.071 | 0.126 | 0.070 | 0.127 |
| 2025-09 | −0.536 | −0.158 | −0.377 | −0.157 | −0.379 |
| 2025-10 | 0.006 | 0.010 | −0.004 | 0.010 | −0.004 |
| 2025-11 | 0.449 | −0.073 | 0.523 | −0.071 | 0.521 |
| 2025-12 | −0.022 | 0.042 | −0.064 | 0.042 | −0.064 |

### nostd version

| Month | Observed | Counterfactual re-estimation | θₜ re-estimation | Counterfactual tall-wide | θₜ tall-wide |
|---|---|---|---|---|---|
| 2023-01 | 0.406 | −0.038 | 0.444 | −0.036 | 0.441 |
| 2023-02 | 0.183 | 0.017 | 0.167 | 0.018 | 0.166 |
| 2023-03 | 0.193 | −0.002 | 0.195 | 0.001 | 0.192 |
| 2023-04 | 0.426 | 0.000 | 0.426 | −0.001 | 0.428 |
| 2023-05 | 0.263 | −0.004 | 0.267 | −0.002 | 0.265 |
| 2023-06 | 1.114 | 0.000 | 1.114 | −0.001 | 1.115 |
| 2023-07 | 0.801 | −0.007 | 0.808 | −0.015 | 0.816 |
| 2023-08 | 0.479 | 0.009 | 0.471 | 0.009 | 0.470 |
| 2023-09 | −0.613 | −0.009 | −0.604 | 0.001 | −0.614 |
| 2023-10 | 0.116 | −0.004 | 0.120 | −0.003 | 0.119 |
| 2023-11 | −0.265 | 0.003 | −0.268 | 0.005 | −0.270 |
| 2023-12 | 0.014 | −0.004 | 0.018 | −0.005 | 0.019 |
| 2024-01 | −0.143 | −0.040 | −0.104 | −0.037 | −0.106 |
| 2024-02 | 0.203 | 0.023 | 0.180 | 0.022 | 0.181 |
| 2024-03 | 0.250 | 0.010 | 0.239 | 0.012 | 0.237 |
| 2024-04 | 0.279 | 0.000 | 0.279 | −0.002 | 0.280 |
| 2024-05 | −0.097 | −0.000 | −0.097 | 0.002 | −0.099 |
| 2024-06 | 0.291 | −0.005 | 0.296 | −0.005 | 0.296 |
| 2024-07 | 0.681 | −0.007 | 0.688 | −0.014 | 0.695 |
| 2024-08 | 0.103 | 0.001 | 0.103 | 0.004 | 0.100 |
| 2024-09 | −0.511 | −0.028 | −0.483 | −0.014 | −0.497 |
| 2024-10 | 0.591 | 0.000 | 0.591 | −0.001 | 0.592 |
| 2024-11 | 0.162 | 0.002 | 0.161 | 0.004 | 0.159 |
| 2024-12 | 0.498 | 0.003 | 0.496 | −0.001 | 0.499 |
| 2025-01 | 0.382 | −0.012 | 0.394 | −0.014 | 0.397 |
| 2025-02 | −0.088 | −0.003 | −0.085 | 0.001 | −0.089 |
| 2025-03 | −0.208 | 0.009 | −0.217 | 0.010 | −0.218 |
| 2025-04 | −0.005 | 0.000 | −0.005 | −0.001 | −0.004 |
| 2025-05 | 0.238 | −0.001 | 0.239 | 0.002 | 0.236 |
| 2025-06 | 0.308 | −0.003 | 0.312 | −0.005 | 0.314 |
| 2025-07 | 0.876 | −0.004 | 0.880 | −0.009 | 0.885 |
| 2025-08 | 0.197 | 0.006 | 0.191 | 0.007 | 0.189 |
| 2025-09 | −0.536 | −0.006 | −0.530 | 0.001 | −0.537 |
| 2025-10 | 0.006 | −0.003 | 0.009 | −0.006 | 0.012 |
| 2025-11 | 0.449 | 0.006 | 0.443 | 0.007 | 0.442 |
| 2025-12 | −0.022 | −0.004 | −0.018 | −0.006 | −0.016 |
