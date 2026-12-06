# Phase 3, step 3.4 — Low-dimensional OLS benchmark

**Date:** 6 November 2026. **Script:** `R/phase3_estimation/17_benchmark_ols.R`. **Choices:** `docs/pre_registered_choices.md`
(unchanged; tag `pre-registration-2026-10-28`). Design document, sections "Low-dimensional benchmark" and
"January 2017 impulse for `CP111`"; outline, Phase 3, step 3.4.

**This report gives only the numbers, without interpretation**: the reading is done together once
all the methods are available. It does **not** contain t statistics, p-values or cumulative effects (step 3.5).

Specification: y = Croatian series deseasonalised with two blocks (`hr_deseas_2blocks`, 2013–2022 means for
the post-period), in percentage points per month, never standardised; predictors = intercept + the same item in the 25
countries (`benchmark_TOTAL_deseas` for `TOTAL`, `benchmark_CP111_deseas` for `CP111`; 12 seasonal means over
2005–2025, not standardised). No lags, no constraints on the β. For `CP111` January 2017 is excluded
from the mean of the Januaries (already in the file) and an impulse enters the pre-period regression, which is 0 in the forecast:
**design document and script 07 coincide**. Estimation over the 216 pre-period months (January 2005 – December 2022), forecast
of the 36 post-period months (January 2023 – December 2025). Month-by-month effect = actual Croatia − OLS forecast.

**Same function as the CV.** The script does not rewrite the OLS: it takes the definition
of `ols_fc` (which sits inside the loop over the origins) from the code of script 07 and runs it with o = 216; raw data and transformations
for the fictitious date (`hr_deseas`, `deseas_ctrl`, `X_bench`) come from the part of script 07 that precedes the
loop, as in script 12. Coefficients and residuals for the report come from the same regression
(`lm.fit` on the same matrix), with a check that they give back the same forecast.

Output: `output/phase3_estimation/benchmark_ols_monthly.csv`, `benchmark_ols_coefficients.csv`,
`benchmark_ols_summary.csv`, `checks_17_benchmark_ols.txt`, `figures/benchmark_ols_TOTAL.png` (format in
`R/phase3_estimation/README.md`).

## 1. Checks before the estimates

| Check | Outcome |
|---|---|
| **A. Fictitious date** (end of the pre-period in December 2019, data treated as at origin 61 of the CV, Croatia NA after the origin): 36 forecasts against `OLS_benchmark` in `cv_forecasts.rds` | maximum difference 0 (`TOTAL` and `CP111`, with the impulse; std and nostd rows, which coincide for the OLS): **OK** |
| **B.** `hr_deseas_2blocks` = `hr_deseas` of script 07 with the origin in December 2022; `benchmark_*_deseas` = `deseas_ctrl` of script 07 over 2005–2025 | maximum difference 0 (both series): **OK** |
| **C. Golden rule**: Croatian post-period replaced by random numbers (i) in the deseasonalised file, (ii) in the raw data, with the seasonal means recomputed | identical forecasts and coefficients (difference 0); identical deseasonalised pre-period: **OK** |
| **D.** Full rank, coefficients without NA, no NA in the 36 forecast and effect months, zero January 2017 residual for `CP111`, forecast from the coefficients = `ols_fc` | **OK** (rank 26 / 27; January 2017 residual of `CP111` −8.9e-16) |

The benchmark predictors use the 25 countries also after December 2022 (seasonal means over 2005–2025 and post-period
values in the forecast), like the controls in the other Phase 3 methods: no Croatian post-period data
enters the estimation.

## 2. Goodness of fit in the pre-period

In-sample R² and RMSE over the observed pre-period months: for `CP111` without January 2017, which the impulse removes from the
estimation.

| Series | Estimation months | Observations for R² and RMSE | Parameters | R² | Adjusted R² | Pre RMSE | sd of y in the pre-period | Post months | NA in the post-period |
|---|---|---|---|---|---|---|---|---|---|
| `TOTAL` | 216 | 216 | 26 (intercept + 25 countries) | 0.634 | 0.586 | 0.230 | 0.381 | 36 | 0 |
| `CP111` | 216 | 215 | 27 (+ impulse) | 0.611 | 0.560 | 0.245 | 0.394 | 36 | 0 |

## 3. Coefficients

OLS over the 216 pre-period months; no standard errors (step 3.5).

| Coefficient | `TOTAL` | `CP111` |
|---|---|---|
| intercept | 0.011 | 0.033 |
| AT | 0.223 | 0.068 |
| BE | −0.003 | −0.132 |
| CY | 0.095 | 0.016 |
| CZ | 0.031 | 0.237 |
| DE | 0.024 | −0.117 |
| DK | 0.009 | 0.270 |
| EE | 0.067 | 0.073 |
| EL | −0.049 | 0.086 |
| ES | −0.012 | 0.112 |
| FI | −0.120 | 0.003 |
| FR | −0.030 | 0.130 |
| HU | −0.020 | 0.053 |
| IE | 0.126 | 0.103 |
| IT | −0.005 | 0.185 |
| LT | 0.069 | 0.030 |
| LU | 0.049 | 0.089 |
| LV | −0.015 | −0.041 |
| MT | −0.088 | 0.057 |
| NL | −0.060 | −0.144 |
| PL | 0.138 | 0.108 |
| PT | −0.059 | −0.101 |
| RO | 0.163 | 0.199 |
| SE | 0.093 | 0.038 |
| SI | 0.230 | −0.014 |
| SK | 0.031 | −0.028 |
| imp17 | — | 2.056 |

## 4. Month-by-month effect

Actual Croatia, OLS forecast and effect (actual − forecast), percentage points per month.

| Month | `TOTAL` actual | `TOTAL` forecast | `TOTAL` effect | `CP111` actual | `CP111` forecast | `CP111` effect |
|---|---|---|---|---|---|---|
| 2023-01 | 0.406 | 0.623 | −0.218 | 3.090 | 0.654 | 2.436 |
| 2023-02 | 0.183 | 0.439 | −0.255 | −0.141 | 0.803 | −0.944 |
| 2023-03 | 0.193 | 0.210 | −0.017 | 0.303 | 0.555 | −0.251 |
| 2023-04 | 0.426 | 0.240 | 0.187 | 0.853 | 0.514 | 0.339 |
| 2023-05 | 0.263 | −0.108 | 0.371 | 0.681 | 0.640 | 0.041 |
| 2023-06 | 1.114 | 0.368 | 0.746 | 0.843 | 0.387 | 0.456 |
| 2023-07 | 0.801 | 0.073 | 0.727 | 1.001 | 0.157 | 0.844 |
| 2023-08 | 0.479 | 0.327 | 0.152 | 0.524 | 0.222 | 0.303 |
| 2023-09 | −0.613 | 0.219 | −0.832 | 0.117 | 0.441 | −0.324 |
| 2023-10 | 0.116 | 0.069 | 0.046 | 0.234 | 0.172 | 0.062 |
| 2023-11 | −0.265 | −0.235 | −0.030 | 0.316 | 0.156 | 0.161 |
| 2023-12 | 0.014 | −0.135 | 0.149 | 0.930 | 0.354 | 0.576 |
| 2024-01 | −0.143 | −0.106 | −0.037 | 0.463 | 0.692 | −0.229 |
| 2024-02 | 0.203 | 0.143 | 0.060 | 0.376 | 0.319 | 0.057 |
| 2024-03 | 0.250 | −0.172 | 0.421 | 0.368 | −0.019 | 0.387 |
| 2024-04 | 0.279 | 0.040 | 0.238 | 0.331 | 0.223 | 0.107 |
| 2024-05 | −0.097 | −0.175 | 0.078 | 0.530 | 0.084 | 0.446 |
| 2024-06 | 0.291 | −0.168 | 0.459 | 0.563 | 0.128 | 0.435 |
| 2024-07 | 0.681 | 0.225 | 0.455 | 0.652 | 0.121 | 0.532 |
| 2024-08 | 0.103 | −0.075 | 0.178 | 0.399 | −0.071 | 0.470 |
| 2024-09 | −0.511 | −0.315 | −0.196 | 0.652 | 0.008 | 0.643 |
| 2024-10 | 0.591 | −0.007 | 0.598 | 0.307 | −0.260 | 0.567 |
| 2024-11 | 0.162 | 0.285 | −0.122 | 0.323 | 0.088 | 0.235 |
| 2024-12 | 0.498 | 0.182 | 0.317 | 0.299 | 0.094 | 0.205 |
| 2025-01 | 0.382 | 0.546 | −0.164 | 0.323 | −0.068 | 0.392 |
| 2025-02 | −0.088 | 0.079 | −0.166 | 0.311 | 0.307 | 0.004 |
| 2025-03 | −0.208 | −0.254 | 0.045 | 0.222 | 0.157 | 0.065 |
| 2025-04 | −0.005 | −0.136 | 0.131 | 0.036 | 0.123 | −0.087 |
| 2025-05 | 0.238 | −0.366 | 0.604 | 0.411 | −0.143 | 0.554 |
| 2025-06 | 0.308 | 0.230 | 0.078 | 0.345 | 0.259 | 0.087 |
| 2025-07 | 0.876 | 0.467 | 0.410 | −0.071 | 0.186 | −0.258 |
| 2025-08 | 0.197 | 0.381 | −0.185 | 0.577 | 0.863 | −0.286 |
| 2025-09 | −0.536 | −0.246 | −0.290 | −0.211 | 0.253 | −0.463 |
| 2025-10 | 0.006 | 0.121 | −0.115 | 0.106 | 0.109 | −0.003 |
| 2025-11 | 0.449 | 0.048 | 0.402 | 0.360 | 0.165 | 0.194 |
| 2025-12 | −0.022 | −0.005 | −0.017 | 0.178 | 0.018 | 0.160 |

Figure: `output/phase3_estimation/figures/benchmark_ols_TOTAL.png` (`TOTAL` from 2020: actual Croatia, value fitted
by the benchmark in the pre-period, counterfactual in the post-period).
