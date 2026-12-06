# Phase 3 — Main estimates

Scripts of the estimates (Phase 3, closed): diagnostics of the Bai and Ng rotation, Bai and Wang, Bai and Ng,
low-dimensional benchmark, FarmTreat, the three headline numbers, step or ramp.

Input: `data/processed/` (controls `*_deseas_std` / `*_deseas_nostd`,
`hr_deseas_2blocks`, `benchmark_*_deseas`, `hr_seasonal_means_2blocks` to return to levels).
Output: `output/phase3_estimation/`.

## Scripts

| Script | What it does | Output |
|---|---|---|
| `13_rho_diagnostics.R` | step 3.0, first step of Phase 3: diagnostics of the Bai and Ng rotation (canonical correlations ρ₁, ρ₂ and rotation R² between the tall PCA 2005–2025 and the wide PCA 2005–2022, k = 2) and rule ρ₂ ≥ 0.71 on `TOTAL` std. Uses Croatia on the pre-period only; consistency check with the CV (December 2019 origin) | `output/phase3_estimation/rho_diagnostics.csv`; report in `docs/phase3_estimation/rho_diagnostics.md` |
| `14_bai_wang.R` | step 3.1: Bai and Wang (2026) on the divisions, k = 2, on `TOTAL` std and nostd: τ*ₜ month by month with intervals (Proposition 1, Newey-West HAC), intercept/loadings decomposition, average effect over the 36 months, t test on a(1) − a(0), Chow F test, intercept-only version; impact test in January 2023 (std, `TOTAL` and `CP111`); robustness k = 1. Before the estimates, check with a fictitious end of the pre-period in December 2019 (origin 61 of the CV): if it does not match, the script stops. Choices in `docs/pre_registered_choices.md`, section 6 | `output/phase3_estimation/bai_wang_{monthly,summary,coefficients}.csv`, `checks_14_bai_wang.txt`; report in `docs/phase3_estimation/bai_wang.md` |
| `15_bai_ng.R` | step 3.3: Bai and Ng (2021) tall-wide on the divisions, k = 2, with re-estimation (main) and without, `TOTAL` std and nostd: θₜ month by month, average effect over the 36 months with CI and p-value (variance of section 7.2 of `pre_registered_choices.md`, HAC with L = 4); January 2023 descriptive only (`TOTAL` and `CP111`); rotation (ρ₁, ρ₂, R²); robustness on the groups (k = 3; projection with k = 14 = PCR). Before the estimates: fictitious date (= CV, origin 61), random Croatian post-period, projection = Bai and Wang pre; if a check fails, the script stops | `output/phase3_estimation/bai_ng_{monthly,summary,rotation}.csv`, `checks_15_bai_ng.txt`; report in `docs/phase3_estimation/bai_ng.md` |
| `16_bai_ng_figures.R` | step 3.3, figures: Bai and Ng θₜ month by month (`TOTAL`, re-estimated and tall-wide), average effect over the 36 months (re-estimated) with its 95% CI band, dashed zero; no intervals for single months. Reads only the outputs of `15_bai_ng.R`, no estimates | `output/phase3_estimation/figures/bai_ng_monthly_{std,nostd}.png` |
| `17_benchmark_ols.R` | step 3.4: low-dimensional OLS benchmark. Croatian y (`hr_deseas_2blocks`, percentage points) on an intercept + the same item in the 25 countries (`benchmark_{TOTAL,CP111}_deseas`), no lags and no standardisation; for `CP111` the January 2017 impulse (0 in the forecast), as in the CV. Estimation over the 216 pre-period months, forecast of the 36 post-period months, effect = actual Croatia − forecast. The `ols_fc` function is taken from the code of script 07 (not rewritten). Before the estimates: fictitious date (= CV, origin 61), deseasonalised files = transformations of script 07, random Croatian post-period; if a check fails, the script stops. No t, p-values or cumulative effects (step 3.5) | `output/phase3_estimation/benchmark_ols_{monthly,coefficients,summary}.csv`, `checks_17_benchmark_ols.txt`, `figures/benchmark_ols_TOTAL.png`; report in `docs/phase3_estimation/benchmark_ols.md` |
| `18_farmtreat.R` | step 3.2: FarmTreat on the groups on `TOTAL`, k = 14 (std) and 21 (nostd): monthly path, cumulative effect on the level, average effect, with bands and p-values from the 181 blocks of 36 months of pre-period residuals; impact test in January 2023 with the CV errors (std, `TOTAL` and `CP111` for step 3.5). Before the estimates, check with a fictitious end of the pre-period in December 2019 (origin 61 of the CV). Choices in `docs/pre_registered_choices.md`, sections 4, 5 and 8 | `output/phase3_estimation/farmtreat_{monthly,summary,lasso}.csv`, `figures/farmtreat_TOTAL.png`, `checks_18_farmtreat.txt` |
| `19_headline_numbers.R` | step 3.5: the three headline numbers, std version, in points on the price level. `TOTAL`: impact in January 2023 (FarmTreat k = 14, main test: t = effect / h = 1 RMSE of the CV, empirical p (1 + #{\|e\| ≥ \|effect\|}) / 62; robustness OLS and Bai and Wang with their own errors; Bai and Ng re-estimated and tall-wide only as a descriptive comparison if ρ₂ ≥ 0.71), FarmTreat cumulative at December 2023 and 2025 (band and p from the blocks, read from `18_farmtreat.R`), average effect over the 36 months of Bai and Wang and Bai and Ng (read from 14 and 15). `CP111`: impact (p / 61, 60 errors without the window containing January 2017), robustness OLS and Bai and Wang; FarmTreat cumulative path descriptive only (appendix), recomputed with the function of script 18 and checked against the impact. No other estimate or inference. Checks: number of CV errors, RMSE = `cv_rmse.csv`, thresholds = design document, t and p = those already saved by 14 and 18, cumulative = sum of the effects; if one fails, the script stops | `output/phase3_estimation/headline_numbers_{summary,cumulative}.csv`, `checks_19_headline_numbers.txt`; note in `docs/phase3_estimation/headline_numbers.md` |
| `python/phase3_estimation/20_persistence.py` | step 3.6, step or ramp (Python, like the scripts in `python/phase1_transformation_choices/`): visual comparison and table with only the numbers already produced by 14, 15, 17 and 18, no new estimates or tests. Two-panel figure: observed monthly inflation and counterfactuals of the four methods; cumulative effect on the level (FarmTreat with the block band; Bai and Ng, Bai and Wang (τ*) and OLS descriptive only). Check: FarmTreat cumulative = sum of the effects | `output/phase3_estimation/persistence_summary.csv`, `figures/persistence_TOTAL.png`; note in `docs/phase3_estimation/persistence.md` |
| `make_paper_tables_bai_wang.R` | tables, numbers (`\bw...` macros) and figures of the paper section on Bai and Wang, read from the CSVs of `14_bai_wang.R`: no estimates | `output/phase3_estimation/paper_bai_wang/` |

Bug fixes during Phase 3: `docs/phase3_estimation/change_log.md`.

## Format of the `17_benchmark_ols.R` files

Numbers in percentage points per month (deseasonalised monthly changes), rounded to 6 decimals.

**`benchmark_ols_monthly.csv`**: one row per series × post-period month (2 × 36 = 72 rows, no NA).

| Column | Content |
|---|---|
| `series` | `TOTAL` or `CP111` |
| `month` | January 2023 … December 2025 (first day of the month) |
| `croatia_actual` | observed Croatia, `hr_deseas_2blocks` (seasonal means of the 2013–2022 block) |
| `ols_forecast` | OLS benchmark counterfactual (coefficients estimated on the pre-period, post-period predictors; `CP111` impulse = 0) |
| `effect` | `croatia_actual − ols_forecast` (positive = Croatian prices rose more than forecast) |

To get the effect on the price level, take the cumulative sum of `effect` over the months (the seasonal
means cancel out); step 3.4 does not compute it.

**`benchmark_ols_coefficients.csv`**: one row per series × coefficient (26 for `TOTAL`, 27 for `CP111`):
`series`, `coefficient` (`intercept`, country code, `imp17` = January 2017 impulse of `CP111`),
`estimate` (OLS over the 216 pre-period months). No standard errors (step 3.5).

**`benchmark_ols_summary.csv`**: one row per series: `pre_months` (216), `impulse_jan2017`, `n_obs` (months over
which R² and RMSE are computed: 216 for `TOTAL`, 215 for `CP111`, without January 2017 which the impulse removes from the
estimation), `n_parameters` (intercept + 25 countries [+ impulse]), `r2_pre`, `r2_adj_pre` (with 26 parameters), `rmse_pre`
(square root of the mean squared residual, in sample), `sd_y_pre`, `post_months` (36), `NA_post` (0).

## Format of the `19_headline_numbers.R` files

Numbers in percentage points on the price level, std version, rounded to 6 decimals. Run order:
after 13, 14, 15, 17 and 18 (it reads their outputs) and after scripts 07–08 of Phase 2.

**`headline_numbers_summary.csv`**: one row per series × outcome × method (`TOTAL`: 5 impact rows, 2 cumulative,
3 average effects; `CP111`: 3 impact rows).

| Column | Content |
|---|---|
| `series` | `TOTAL` or `CP111` |
| `outcome` | `impact_jan2023`, `cumulative_dec2023`, `cumulative_dec2025`, `avg_effect_36_months` |
| `method` | `FarmTreat` (k = 14), `OLS_benchmark`, `BaiWang_pre` (k = 2), `BaiNg_reest`, `BaiNg_tw` (k = 2) |
| `role` | `main` (FarmTreat), `robustness` (OLS and Bai and Wang at the impact), `comparison (descriptive)` (Bai and Ng at the impact), `average effect` / `comparison` (average effect over the 36 months) |
| `effect` | impact = observed − counterfactual in January 2023; cumulative = sum of the monthly effects since January 2023; average effect as in the source script |
| `cv_rmse_h1` | RMSE of the method's CV errors at h = 1 (only rows with an impact test) |
| `threshold` | 1.96 × `cv_rmse_h1` (`qnorm(0.975)`, as in scripts 14 and 18) |
| `threshold_design` | threshold in the design document and in `pre_registered_choices.md` (sections 4 and 5), for the check |
| `t` | `effect / cv_rmse_h1` |
| `n_cv_errors` | CV errors at h = 1 used: 61 (`TOTAL`), 60 (`CP111`, without the December 2016 origin) |
| `p_value` | impact: (1 + #{\|e\| ≥ \|effect\|}) / (`n_cv_errors` + 1); cumulative: p from the 181 blocks (`18_farmtreat.R`); average effect: p from script 14 or 15 |
| `p_method` | where the p-value comes from |
| `band_low`, `band_high` | cumulative: 95% band from the blocks; average effect: 95% CI from script 14 or 15; empty at the impact |
| `significant_t` | `yes` if \|t\| ≥ 1.96 (only rows with t) |
| `significant_p` | `yes` if `p_value` < 0.05 (rows with a p-value) |
| `note` | number of errors and formula of p, or value of ρ₂ and rule for Bai and Ng |

Bai and Ng rows: only if ρ₂ (`TOTAL` std, `rho_diagnostics.csv`) ≥ 0.71; otherwise `effect` is empty with a
note. At the impact Bai and Ng has no t or p (`pre_registered_choices.md`, section 7.1: "impact as a comparison").

**`headline_numbers_cumulative.csv`**: one row per series × post-period month (2 × 36 = 72 rows).
`series`, `method` (`FarmTreat`), `use` (`TOTAL`: "main text (block bands)"; `CP111`: "appendix, descriptive
only"), `month`, `h` (1–36), `effect` (monthly), `cumulative` (sum since January 2023),
`cum_band_low`, `cum_band_high`, `cum_p_blocks` (95% band and p from the blocks, copied from
`farmtreat_monthly.csv`; empty for `CP111`, which has no inference).

## Format of `persistence_summary.csv` (`python/phase3_estimation/20_persistence.py`)

One row per tool of the joint reading (design document, Sec. "Persistence"), `TOTAL` std, numbers copied from the outputs of 14, 15 and 18: `tool` (FarmTreat, Bai and Wang, Bai and Ng (re-estimated)), `quantity` (`impact_jan2023`, `cumulative_dec2023`, `cumulative_dec2025`, `avg_effect_36_months`, `diff_intercept_a1_minus_a0`), `unit` (points on the level or points per month), `estimate`, `band_low`, `band_high` (block band or 95% CI), `p_value`, `source` (script and type of inference).
