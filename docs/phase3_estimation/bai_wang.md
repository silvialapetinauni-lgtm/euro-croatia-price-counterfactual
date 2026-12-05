# Phase 3, step 3.1 — Bai and Wang (2026)

**Date:** 28 October 2026. **Script:** `R/phase3_estimation/14_bai_wang.R`. **Choices:** `docs/pre_registered_choices.md`,
sections 5 and 6 (tag `pre-registration-2026-10-28` on commit `075f64f`, merge of PR #25). Design document
v2.15, Sec. 9.1, 9.2, 9.5, 9.8, 9.9.

**This report gives only the numbers, without interpretation**: the reading is done jointly once all
the methods are available.

Specification: division controls (325 series, `deseas` file), k = 2, PCA on January 2005 –
December 2025; pre-period January 2005 – December 2022 (216 months), post period January 2023 – December 2025 (36 months).
Croatian series deseasonalised with two blocks (2013–2022 means for the post period), in percentage points per month.
Steps 1–9 on `TOTAL`, std version (main) and nostd (comparison); `CP111` only in the impact test.
Newey and West HAC errors (Bartlett, L = 4 in the pre-period, 3 in the post period, 4 on the whole sample), without
degrees-of-freedom correction. Month-by-month variance V_t = V_t^reg + V_t^f (Proposition 1, App.
A.2 of the paper). As decided, **the cumulative effect at December 2023 or 2025 is not computed** with Bai and Wang.

Output: `output/phase3_estimation/bai_wang_monthly.csv` (τ*_t, intervals, decomposition),
`bai_wang_summary.csv` (average effect, tests, intercept only, impact, k = 1), `bai_wang_coefficients.csv`,
`checks_14_bai_wang.txt`.

## 1. Checks before the estimates

| Check | Outcome |
|---|---|
| **Fake date** (end of the pre-period in December 2019, data treated as at CV origin 61): Bai and Wang pre counterfactuals over the 36 months 2020–2022 against `cv_forecasts.rds` | maximum difference 4.4e-16 (`TOTAL` and `CP111`, std and nostd): **OK** |
| Fake date: a(0), λ(0) against those recovered from the 36 CV forecasts (exact fit, maximum residual 2.8e-16) | maximum difference 1.1e-16: **OK** |
| Average effect = post-period mean of (observed − a(0) − λ(0)′f_t) | difference 0: **OK** |
| c̄′Σ₁c̄ = HAC long-run variance of the post-period residuals / 36 | difference ≤ 8.7e-19: **OK** |
| τ*_t = intercept part + loadings part | maximum difference 1.1e-16: **OK** |
| HAC lags: pre, post, whole sample | 4, 3, 4: **OK** |
| Impact test: RMSE at h = 1 recomputed from the CV errors = `cv_rmse.csv` | **OK** (61 errors `TOTAL`, 60 `CP111`) |

## 2. Coefficients (`TOTAL`)

Regression of Croatia on (1, f_t); HAC standard error in brackets.

| Version | Regime | Months | HAC lag | a | λ₁ | λ₂ |
|---|---|---|---|---|---|---|
| std | pre | 216 | 4 | 0.012 (0.017) | −0.256 (0.023) | 0.088 (0.021) |
| std | post | 36 | 3 | 0.168 (0.055) | −0.197 (0.063) | 0.133 (0.050) |
| nostd | pre | 216 | 4 | −0.000 (0.041) | 0.008 (0.020) | 0.020 (0.021) |
| nostd | post | 36 | 3 | 0.231 (0.051) | −0.345 (0.049) | 0.339 (0.068) |

## 3. Average effect, tests and intercept only (`TOTAL`)

95% intervals with the normal (± 1.96 standard errors); two-sided p-values.

| Quantity | Version | Estimate | Standard error | 95% CI | Statistic | p-value |
|---|---|---|---|---|---|---|
| **Average effect over the 36 months** τ̄* | std | 0.113 | 0.063 | [−0.009; 0.236] | z = 1.81 | 0.070 |
| | nostd | 0.198 | 0.069 | [0.062; 0.334] | z = 2.85 | 0.004 |
| t test of a(1) − a(0) = 0 | std | 0.157 | 0.057 | [0.044; 0.269] | t = 2.73 | 0.006 |
| | nostd | 0.232 | 0.065 | [0.104; 0.360] | t = 3.54 | < 0.001 |
| Chow, classical F for a break in January 2023, df = (3, 246) | std | — | — | — | F = 2.73 | 0.045 |
| | nostd | — | — | — | F = 8.97 | < 0.001 |
| Intercept only: coefficient of the post dummy (252 months, HAC L = 4) | std | 0.122 | 0.056 | [0.011; 0.232] | z = 2.16 | 0.031 |
| | nostd | 0.199 | 0.072 | [0.058; 0.341] | z = 2.76 | 0.006 |

Composition of the variance of the average effect: c̄′(Σ₀ + Σ₁)c̄ = 0.00391 (std) and 0.00435 (nostd); factor
term (1/36²) Σ_t V_t^f = 0.0000072 (std) and 0.00047 (nostd).

The average effect and the intercept-only version are **our additions** to the paper (design document
Sec. 9.2 and 9.5). The intercept-only version is our robustness check for the short post period: a single
2005–2025 regression of y on (1, f_t, post dummy) with λ common to the two periods, **distinct from the "intercept
shift" of Sec. 5.3 of the paper**.

## 4. Impact test (January 2023, std version): robustness for step 3.2

Individual counterfactual y(0) = a(0) + λ(0)′f in January 2023 (for `CP111` with the January
2017 impulse in the pre-period regression). t = effect / CV RMSE at h = 1 of Bai and Wang; empirical p-value
(1 + #{|e| ≥ |effect|}) / (n + 1) on the CV errors at h = 1 (`CP111` without the window containing January
2017), as in `docs/pre_registered_choices.md`, sections 4 and 5.

| Series | Observed | Counterfactual | Effect | CV RMSE h = 1 (errors) | Threshold (1.96 × RMSE) | t | empirical p |
|---|---|---|---|---|---|---|---|
| `TOTAL` | 0.406 | 0.815 | −0.409 | 0.232 (61) | 0.455 | −1.76 | 0.113 (= 7/62) |
| `CP111` | 3.090 | 1.190 | 1.901 | 0.336 (60) | 0.658 | 5.66 | 0.016 (= 1/61) |

## 5. Robustness in the appendix: k = 1 (point estimates only)

| Version | Average effect over the 36 months | a(1) − a(0) |
|---|---|---|
| std | 0.068 | 0.113 |
| nostd | 0.195 | 0.193 |

No standard errors or intervals: only sign and order of magnitude are read (`pre_registered_choices.md`,
section 1).

## 6. τ*_t month by month (`TOTAL`)

τ*_t = [a(1) − a(0)] + [λ(1) − λ(0)]′f_t, in percentage points per month; 95% CI = τ*_t ± 1.96 √(V_reg +
V_f). "Pre counterfactual" = a(0) + λ(0)′f_t. Values with more digits in `bai_wang_monthly.csv`.

### std version (main)

| Month | Observed | Pre counterfactual | τ*ₜ | 95% CI | Intercept part | Loadings part | √V_reg | √V_f |
|---|---|---|---|---|---|---|---|---|
| 2023-01 | 0.406 | 0.815 | −0.149 | [−0.673; 0.375] | 0.157 | −0.305 | 0.266 | 0.026 |
| 2023-02 | 0.183 | 0.587 | −0.082 | [−0.484; 0.320] | 0.157 | −0.239 | 0.204 | 0.016 |
| 2023-03 | 0.193 | 0.270 | −0.037 | [−0.348; 0.275] | 0.157 | −0.193 | 0.158 | 0.015 |
| 2023-04 | 0.426 | 0.228 | 0.039 | [−0.170; 0.248] | 0.157 | −0.118 | 0.105 | 0.020 |
| 2023-05 | 0.263 | −0.068 | 0.038 | [−0.204; 0.279] | 0.157 | −0.119 | 0.122 | 0.020 |
| 2023-06 | 1.114 | 0.155 | 0.075 | [−0.088; 0.238] | 0.157 | −0.082 | 0.081 | 0.017 |
| 2023-07 | 0.801 | 0.190 | 0.111 | [−0.032; 0.254] | 0.157 | −0.045 | 0.072 | 0.015 |
| 2023-08 | 0.479 | 0.314 | 0.215 | [−0.047; 0.476] | 0.157 | 0.058 | 0.132 | 0.015 |
| 2023-09 | −0.613 | 0.146 | 0.173 | [0.020; 0.326] | 0.157 | 0.017 | 0.076 | 0.018 |
| 2023-10 | 0.116 | −0.086 | 0.148 | [0.022; 0.274] | 0.157 | −0.009 | 0.062 | 0.015 |
| 2023-11 | −0.265 | −0.226 | 0.158 | [−0.007; 0.323] | 0.157 | 0.001 | 0.083 | 0.014 |
| 2023-12 | 0.014 | −0.071 | 0.137 | [0.012; 0.263] | 0.157 | −0.019 | 0.063 | 0.013 |
| 2024-01 | −0.143 | 0.102 | 0.058 | [−0.124; 0.241] | 0.157 | −0.098 | 0.091 | 0.019 |
| 2024-02 | 0.203 | 0.208 | 0.183 | [0.001; 0.364] | 0.157 | 0.026 | 0.091 | 0.015 |
| 2024-03 | 0.250 | −0.088 | 0.163 | [0.039; 0.288] | 0.157 | 0.007 | 0.062 | 0.014 |
| 2024-04 | 0.279 | 0.097 | 0.117 | [−0.009; 0.243] | 0.157 | −0.040 | 0.062 | 0.017 |
| 2024-05 | −0.097 | −0.108 | 0.135 | [−0.001; 0.271] | 0.157 | −0.022 | 0.068 | 0.014 |
| 2024-06 | 0.291 | −0.085 | 0.090 | [−0.082; 0.262] | 0.157 | −0.067 | 0.087 | 0.012 |
| 2024-07 | 0.681 | 0.296 | 0.102 | [−0.075; 0.279] | 0.157 | −0.055 | 0.089 | 0.017 |
| 2024-08 | 0.103 | −0.082 | 0.138 | [0.012; 0.265] | 0.157 | −0.018 | 0.064 | 0.011 |
| 2024-09 | −0.511 | −0.247 | 0.100 | [−0.120; 0.319] | 0.157 | −0.057 | 0.111 | 0.015 |
| 2024-10 | 0.591 | 0.122 | 0.147 | [0.019; 0.275] | 0.157 | −0.010 | 0.063 | 0.015 |
| 2024-11 | 0.162 | −0.030 | 0.200 | [0.056; 0.343] | 0.157 | 0.043 | 0.072 | 0.012 |
| 2024-12 | 0.498 | 0.138 | 0.209 | [0.021; 0.397] | 0.157 | 0.052 | 0.095 | 0.013 |
| 2025-01 | 0.382 | 0.361 | 0.088 | [−0.117; 0.292] | 0.157 | −0.069 | 0.102 | 0.021 |
| 2025-02 | −0.088 | 0.072 | 0.103 | [−0.029; 0.235] | 0.157 | −0.054 | 0.066 | 0.013 |
| 2025-03 | −0.208 | −0.185 | 0.100 | [−0.094; 0.294] | 0.157 | −0.057 | 0.098 | 0.012 |
| 2025-04 | −0.005 | −0.006 | 0.118 | [−0.011; 0.247] | 0.157 | −0.039 | 0.063 | 0.019 |
| 2025-05 | 0.238 | −0.153 | 0.095 | [−0.091; 0.282] | 0.157 | −0.061 | 0.095 | 0.012 |
| 2025-06 | 0.308 | 0.125 | 0.118 | [−0.011; 0.246] | 0.157 | −0.039 | 0.064 | 0.016 |
| 2025-07 | 0.876 | 0.258 | 0.099 | [−0.065; 0.264] | 0.157 | −0.057 | 0.083 | 0.014 |
| 2025-08 | 0.197 | 0.070 | 0.130 | [0.005; 0.254] | 0.157 | −0.027 | 0.059 | 0.024 |
| 2025-09 | −0.536 | −0.156 | 0.173 | [0.031; 0.315] | 0.157 | 0.017 | 0.071 | 0.017 |
| 2025-10 | 0.006 | 0.010 | 0.181 | [0.052; 0.310] | 0.157 | 0.025 | 0.065 | 0.012 |
| 2025-11 | 0.449 | −0.074 | 0.241 | [0.049; 0.433] | 0.157 | 0.085 | 0.097 | 0.014 |
| 2025-12 | −0.022 | 0.042 | 0.170 | [0.045; 0.294] | 0.157 | 0.013 | 0.062 | 0.014 |

### nostd version (comparison)

| Month | Observed | Pre counterfactual | τ*ₜ | 95% CI | Intercept part | Loadings part | √V_reg | √V_f |
|---|---|---|---|---|---|---|---|---|
| 2023-01 | 0.406 | −0.037 | 0.147 | [−0.477; 0.770] | 0.232 | −0.085 | 0.137 | 0.287 |
| 2023-02 | 0.183 | 0.016 | 0.143 | [−0.172; 0.458] | 0.232 | −0.089 | 0.083 | 0.138 |
| 2023-03 | 0.193 | −0.002 | 0.052 | [−0.182; 0.285] | 0.232 | −0.180 | 0.068 | 0.098 |
| 2023-04 | 0.426 | 0.000 | 0.343 | [0.098; 0.588] | 0.232 | 0.111 | 0.068 | 0.105 |
| 2023-05 | 0.263 | −0.004 | 0.094 | [−0.113; 0.300] | 0.232 | −0.138 | 0.068 | 0.081 |
| 2023-06 | 1.114 | 0.000 | 0.275 | [0.126; 0.424] | 0.232 | 0.043 | 0.066 | 0.037 |
| 2023-07 | 0.801 | −0.007 | 0.785 | [0.456; 1.114] | 0.232 | 0.553 | 0.104 | 0.131 |
| 2023-08 | 0.479 | 0.009 | 0.201 | [−0.040; 0.442] | 0.232 | −0.031 | 0.070 | 0.101 |
| 2023-09 | −0.613 | −0.009 | −0.368 | [−0.655; −0.080] | 0.232 | −0.599 | 0.099 | 0.108 |
| 2023-10 | 0.116 | −0.004 | 0.208 | [0.033; 0.382] | 0.232 | −0.024 | 0.067 | 0.059 |
| 2023-11 | −0.265 | 0.003 | 0.101 | [−0.112; 0.314] | 0.232 | −0.131 | 0.066 | 0.086 |
| 2023-12 | 0.014 | −0.004 | 0.273 | [0.088; 0.458] | 0.232 | 0.042 | 0.068 | 0.065 |
| 2024-01 | −0.143 | −0.039 | 0.147 | [−0.509; 0.803] | 0.232 | −0.085 | 0.143 | 0.303 |
| 2024-02 | 0.203 | 0.022 | 0.267 | [−0.175; 0.709] | 0.232 | 0.035 | 0.095 | 0.205 |
| 2024-03 | 0.250 | 0.010 | 0.093 | [−0.214; 0.401] | 0.232 | −0.138 | 0.073 | 0.139 |
| 2024-04 | 0.279 | 0.000 | 0.347 | [0.120; 0.573] | 0.232 | 0.115 | 0.068 | 0.093 |
| 2024-05 | −0.097 | −0.000 | 0.084 | [−0.154; 0.322] | 0.232 | −0.148 | 0.066 | 0.102 |
| 2024-06 | 0.291 | −0.005 | 0.247 | [0.066; 0.429] | 0.232 | 0.016 | 0.068 | 0.063 |
| 2024-07 | 0.681 | −0.006 | 0.746 | [0.380; 1.111] | 0.232 | 0.514 | 0.100 | 0.157 |
| 2024-08 | 0.103 | 0.001 | 0.045 | [−0.256; 0.346] | 0.232 | −0.187 | 0.067 | 0.138 |
| 2024-09 | −0.511 | −0.029 | −0.675 | [−1.079; −0.271] | 0.232 | −0.907 | 0.153 | 0.139 |
| 2024-10 | 0.591 | 0.000 | 0.325 | [0.118; 0.531] | 0.232 | 0.093 | 0.067 | 0.081 |
| 2024-11 | 0.162 | 0.002 | 0.092 | [−0.187; 0.371] | 0.232 | −0.140 | 0.066 | 0.126 |
| 2024-12 | 0.498 | 0.003 | 0.462 | [0.207; 0.716] | 0.232 | 0.230 | 0.074 | 0.107 |
| 2025-01 | 0.382 | −0.012 | 0.422 | [−0.020; 0.864] | 0.232 | 0.190 | 0.083 | 0.210 |
| 2025-02 | −0.088 | −0.003 | −0.037 | [−0.358; 0.285] | 0.232 | −0.268 | 0.071 | 0.148 |
| 2025-03 | −0.208 | 0.008 | 0.148 | [−0.080; 0.376] | 0.232 | −0.084 | 0.070 | 0.093 |
| 2025-04 | −0.005 | 0.000 | 0.326 | [0.125; 0.527] | 0.232 | 0.094 | 0.067 | 0.077 |
| 2025-05 | 0.238 | −0.001 | −0.002 | [−0.320; 0.317] | 0.232 | −0.233 | 0.069 | 0.147 |
| 2025-06 | 0.308 | −0.003 | 0.366 | [0.171; 0.561] | 0.232 | 0.134 | 0.070 | 0.070 |
| 2025-07 | 0.876 | −0.004 | 0.571 | [0.277; 0.865] | 0.232 | 0.340 | 0.083 | 0.125 |
| 2025-08 | 0.197 | 0.006 | 0.133 | [−0.086; 0.351] | 0.232 | −0.099 | 0.068 | 0.088 |
| 2025-09 | −0.536 | −0.006 | −0.204 | [−0.475; 0.066] | 0.232 | −0.436 | 0.084 | 0.110 |
| 2025-10 | 0.006 | −0.003 | 0.437 | [0.254; 0.620] | 0.232 | 0.205 | 0.074 | 0.057 |
| 2025-11 | 0.449 | 0.006 | 0.156 | [−0.069; 0.382] | 0.232 | −0.075 | 0.067 | 0.093 |
| 2025-12 | −0.022 | −0.004 | 0.370 | [0.180; 0.560] | 0.232 | 0.138 | 0.071 | 0.066 |
