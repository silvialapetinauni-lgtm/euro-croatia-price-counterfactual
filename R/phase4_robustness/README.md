# Phase 4 — Placebos and robustness

Choices: `docs/pre_registered_choices.md`, section 9 (placebo in time, decided on 7 November 2026 before the estimates).
Decisions of 7 November 2026:
- a single placebo in time, in January 2017 with 36 months of post-period (not the two 24-month placebos of the design document);
- placebo in space only with FarmTreat on `TOTAL`;
- **no new robustness checks**: the robustness checks reported are those already obtained in Phase 3;
- no estimates for the limitations (classes, Norway and Switzerland, COVID, price caps, etc.).

Output: `output/phase4_robustness/`. Reports: `docs/phase4_robustness/`.

**Status: Phase 4 closed** (PR #39–#40). Placebo in space on the `CP111` impact (`23_placebo_space_cp111.R`):
**used in the paper since 9 November 2026**, as a check of the `CP111` result and not as a test; the rule was written before estimating it, but the decision to run it came after seeing the `TOTAL` results and the decision to use it after seeing its result: it is read as a check of the `CP111` result, not as a test, and the paper discloses this
(`pre_registered_choices.md`, section 11).

## Scripts

| Script | What it does | Output |
|---|---|---|
| `21_placebo_time.R` | step 4.1: placebo in time, fictitious date January 2017 (`placebo_dates` in `R/config.R`), fictitious post January 2017 – December 2019, no data after December 2019; `TOTAL` std. Data as at the December 2016 origin of the CV. FarmTreat (k = 14): impact (t and p with the CV errors without that origin, n = 60), cumulative at 12 and 36 months and average effect with the 109 blocks of the fictitious pre-period. Bai and Wang: impact and average effect with HAC CI. OLS: impact. Bai and Ng descriptive only (ρ₂ = 0.683 < 0.71). Functions taken from 14 and 18 without rewriting them. Checks: forecasts = CV, actual Croatia = CV, truncated data, 109 blocks; if one fails the script stops | `output/phase4_robustness/placebo_time_{summary,monthly}.csv`, `checks_21_placebo_time.txt`; report in `docs/phase4_robustness/placebo_time.md` |
| `22_placebo_space.R` | step 4.2: placebo in space with FarmTreat (k = 14, std) on `TOTAL`, rule in section 10 of `pre_registered_choices.md`. The 14 pool countries in the EU since before 2004 take turns as the fictitious treated unit in January 2023: the country's `TOTAL` deseasonalised with one set of pre-period means; controls = group panel of the actual estimate without the country's series (Croatia never among the controls). Statistic: post RMSE / pre RMSE; rank of Croatia among 15. Impact and cumulative descriptive. Checks: Croatia = Phase 3, series removed, deseasonalisation; if one fails the script stops | `output/phase4_robustness/placebo_space_{summary,monthly}.csv`, `figures/placebo_space.png`, `checks_22_placebo_space.txt`; report in `docs/phase4_robustness/placebo_space.md` |
| `23_placebo_space_cp111.R` | step 4.2b, **used as a check** since 9 November 2026 (section 11 of `pre_registered_choices.md`; run after seeing the `TOTAL` results, used after seeing its own): placebo in space on the `CP111` impact with FarmTreat, same 14 countries and same controls as script 22. Statistic: \|impact in January 2023\| / pre RMSE; rank of Croatia among 15 | `output/phase4_robustness/placebo_space_cp111_summary.csv`, `figures/placebo_space_cp111.png`, `checks_23_placebo_space_cp111.txt`; note in `docs/phase4_robustness/placebo_space_cp111.md` |

## Format of the `21_placebo_time.R` files

Percentage points, rounded to 6 decimals.

**`placebo_time_summary.csv`**: one row per method × quantity. `method`; `quantity` (`impact_jan2017`,
`cumulative_dec2017`, `cumulative_dec2019`, `avg_effect_36_months`); `estimate` (placebo); `actual_estimate_phase3`
(the same quantity on the actual post-period, January 2023 – December 2025, for comparison); `cv_rmse_h1`, `threshold`,
`t`, `n_cv_errors` (impact only); `p_value`; `band_low`, `band_high` (blocks or 95% CI); `p_method`;
`no_effect` (`yes` / `no` according to section 9 of `pre_registered_choices.md`; empty for Bai and Ng, descriptive).

**`placebo_time_monthly.csv`**: FarmTreat, 36 rows (January 2017 – December 2019): `observed`,
`counterfactual`, `effect`, `band_low`, `band_high` (monthly), `cumulative`, `cum_band_low`,
`cum_band_high`, `cum_p_blocks`.

## Format of the `22_placebo_space.R` files

**`placebo_space_summary.csv`**: one row per unit (Croatia and the 14 countries), in rank order.
`unit` (country code, `HR` = Croatia); `rmse_pre` (square root of the mean squared residual over the 216
pre-period months); `rmse_post` (square root of the mean squared monthly effect over the 36 post-period months);
`ratio` (`rmse_post / rmse_pre`, the statistic read); `impact_jan2023`, `cumulative_dec2025`
(descriptive, points on the level); `n_lasso` (series chosen by the lasso); `rank` (1 = largest
ratio); `p_croatia` (only in the `HR` row: (1 + #placebos with ratio ≥ Croatia) / 15).

**`placebo_space_monthly.csv`**: one row per unit × post-period month (15 × 36): `unit`, `month`, `h`,
`effect` (monthly), `cumulative`.

## Format of `placebo_space_cp111_summary.csv` (`23_placebo_space_cp111.R`)

One row per unit (Croatia and 14 countries), in rank order: `unit`, `impact_jan2023` (points on the
level, descriptive), `rmse_pre` (Croatia: pre-period without January 2017), `normalised_impact`
(\|impact\| / `rmse_pre`, the statistic read), `n_lasso`, `rank`, `p_croatia` (`HR` only).
