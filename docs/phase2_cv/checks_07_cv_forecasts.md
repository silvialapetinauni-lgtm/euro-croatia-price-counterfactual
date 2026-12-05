# Checks of `07_cv_forecasts.R` (Phase 2, steps 2.1–2.3) — 24 October 2026

Script: [`R/phase2_cv/07_cv_forecasts.R`](../../R/phase2_cv/07_cv_forecasts.R); file format in
[`R/phase2_cv/README.md`](../../R/phase2_cv/README.md). Output in `output/phase2_cv/`; the numbers below
come from `output/phase2_cv/checks_cv.txt`, which the script rewrites at every run.

| # | Check | Outcome |
|---|---|---|
| 1 | The script runs end to end without manual steps | **OK** — `Rscript R/phase2_cv/07_cv_forecasts.R`, 5 minutes, 737,856 rows (those expected with `cv_k_max` = 40 from step 2.5; they were 368,928 before Bai and Ng and 386,496 with k up to 20) |
| 2 | Dates of the first and last origin | **OK** — see below |
| 3 | OLS benchmark identical in the two versions | **OK** — maximum difference 0 for `TOTAL` and `CP111` |
| 4 | PCR and FarmTreat different in the two versions | **OK** — maximum difference 1.8 points with k = 1..40 (1.3–1.7 with k ≤ 20; Bai and Wang pre: 0.8–1.1; Bai and Ng: 0.2–1.0) |
| 5 | k = 14, std, level RMSE of `TOTAL` close to v2.8 (0.41 and 0.90) | **OK** — PCR 0.414 and 0.900; FarmTreat 0.411 and 0.893 |
| + | Golden rule: Croatian data after the origin do not enter the estimates | **OK** — see below |
| 6 | With Bai and Ng added, the forecasts of the other methods stay those of PR #13 | **OK** — maximum difference 0 on all 368,928 rows (`forecast` and `actual`); lasso identical. The script compares with the file present before the run: at the first run it was the one from PR #13, also checked on the `.csv` |
| 7 | Bai and Ng, projection variant (Croatian pre-period on the tall factors) = Bai and Wang pre | **OK** — maximum difference 0 |
| 8 | Bai and Ng firewall: Croatian data after the origin replaced by random numbers | **OK** — identical forecasts (difference 0), origins t = 130 and 160 |

## 2. Origin dates

- First origin: estimation Jan 2005 – Dec 2014, forecast Jan 2015 – Dec 2017.
- Last origin (61st): estimation Jan 2005 – Dec 2019, forecast Jan 2020 – Dec 2022.
- No month after December 2022 is touched by the CV (neither controls nor the Croatian series).

## 3–4. The two versions

Maximum difference, over all origins, k and horizons, between the `std` and `nostd` forecast:

| Method | `TOTAL` | `CP111` |
|---|---|---|
| OLS benchmark | 0 | 0 |
| PCR (groups, k = 1..40) | 1.82 | 1.76 |
| FarmTreat (groups, k = 1..40) | 1.82 | 1.76 |
| Bai and Wang pre (divisions, k = 2) | 1.06 | 0.81 |
| Bai and Ng tall-wide (divisions, k = 2) | 0.92 | 0.20 |
| Bai and Ng with re-estimation (divisions, k = 2) | 1.00 | 0.46 |

The benchmark is computed inside the same function with the `standardise` option, so check 3
verifies that the option only touches the controls. In the lasso it is now `glmnet(..., standardize = standardise)`:
in the `nostd` version the lasso almost never selects anything (at k = 14: 0% of the origins for `TOTAL`,
2% for `CP111`), against 33% in the `std` version.

## 5. Comparison with v2.8 (`TOTAL`, std, level RMSE, percentage points)

| Method | k | h = 1 | h = 12 | h = 36 | v2.8 (design document, Sec. 10) |
|---|---|---|---|---|---|
| OLS benchmark | — | 0.263 | 0.918 | 3.931 | 0.26 / 0.92 / 3.93 |
| Bai and Wang pre (divisions) | 2 | 0.232 | 1.063 | 4.072 | 0.23 / 1.06 / 4.07 |
| PCR (groups) | 14 | 0.238 | 0.414 | 0.900 | 0.24 / 0.41 / 0.90 |
| FarmTreat (groups) | 14 | 0.239 | 0.411 | 0.893 | 0.24 / 0.41 / 0.90 |

All `TOTAL` numbers match v2.8 to the second decimal: reading the `*_raw_inflation` files
of `data/processed/` instead of `data/raw/` changes nothing.

## Golden rule (extra check)

Test done by hand (not in the script): the script is rerun on two origins (t = 130, Oct 2015,
January 2017 in the forecast; t = 160, Apr 2018, January 2017 in the estimation) replacing `HR_TOTAL` and
`HR_CP111` after the origin with random numbers. The forecasts stay **identical** (maximum difference
0); only the `actual` column changes. Croatian seasonal means, coefficients and lasso therefore use only
the months up to the origin.

## Notes for steps 2.4–2.7 (Silvia)

1. **The lasso for `TOTAL` is not always empty.** The design document (Sec. 9.3, "Outcome in the CV (v2.8)") says that with
   k = 14 the lasso selects nothing for `TOTAL`. Here, `std` version, it selects at least one series in
   20 origins out of 61 (almost always `ES_CP073`, transport services in Spain; sometimes `DE_CP074`,
   `CY_CP072`). The RMSE hardly changes (0.411 against 0.414 at h = 12), so the conclusion "the
   FarmTreat counterfactual is in practice the PCR one" holds; the sentence in the
   design document must be corrected, though. For `CP111` (std, k = 14) it selects 1–7 series in 33% of the origins. Details in
   `output/phase2_cv/lasso_selection_cv.csv`.
2. **January 2017 for `CP111`.** In the origins before January 2017 (the first 25) that month is among
   the forecast months and `actual` contains the VAT jump (impulse at 0 in the forecast). The filter
   on windows "without January 2017" (as in v2.8) is applied on the file, with the `month` column.
3. **Bai and Wang pre** is already in the file (`method = "BaiWang_pre"`, divisions, k = 2, both
   versions).
4. **Bai and Ng** has been in the file since 25 October (`BaiNg_tw`, `BaiNg_reest`): see the section below.
5. k is chosen in step 2.5 (script 10): k = 14 in the std version, k = 21 in nostd. The file now has
   k = 1..40 for PCR and FarmTreat (extended grid); the rows with k ≤ 20 have not changed (check 6).
6. **Seasonality of `CP111` (to be decided in step 2.7).** With the two blocks, std version, without
   the windows containing January 2017, no method beats the benchmark at 12 and 36 months (PCR k = 14:
   0.33 / 1.24 / 2.71; benchmark 0.37 / 1.19 / 2.15). With the v2.8 seasonality (one set of
   means + 2013 step) the same code recovers exactly the numbers of the design document (PCR 0.32 /
   1.02 / 2.02; benchmark 0.37 / 1.31 / 2.19). Full table in design document v2.14 (Table 25).
7. **Non-standardised version:** the best PCR k for `TOTAL` at h = 12 is 20, the maximum
   of the grid (`cv_k_max` in `R/config.R`): consider extending it.

## Bai and Ng (2021) tall-wide (Silvia, 25 October)

Function `bai_ng` of `07_cv_forecasts.R`, called in the loop over origins in place of the
placeholder. Divisions, k = 2, without and with re-estimation (`BaiNg_tw`, `BaiNg_reest`), std and nostd versions.
For each origin o:

1. **Tall block**: the same PCA of the controls used for Bai and Wang pre (months 1..o+36). This gives the
   factors `F_tall`.
2. **Wide block**: months 1..o, controls plus the Croatian series. The Croatian series is treated like the
   controls: in the std version it is standardised with mean and sd up to the origin, in nostd it is only
   centred. This gives the loadings `Λ_wide`, including the Croatian one.
3. **Rotation**: the control loadings of the tall PCA are regressed on those of the wide PCA; the
   resulting matrix is `H`.
4. **Counterfactual**: `F_tall,t' H Λ_wide,HR`, brought back to percentage points (× sd, + mean). The
   intercept makes the mean of the Croatian residual in the pre-period zero, like the Bai and Wang intercept.
5. **Re-estimation**: the missing Croatian cells are filled with the counterfactual, a PCA is redone on the
   full panel (months 1..o+36) and the Croatian common component in the forecast months is recomputed.

**`CP111`, January 2017**: Bai and Ng has no impulse. If January 2017 falls in the estimation it is treated as
a missing cell: it is outside the wide block and the Croatian mean, and in the re-estimation it is filled by the model.
This is the equivalent of the impulse in the other methods, because an impulse in OLS is equivalent to dropping
that observation.

### What we find

**Up to the June 2018 origins Bai and Ng coincides with Bai and Wang pre**, as expected from the
design document (Sec. 9.4): with a single treated unit, same panel and same k, only the way of estimating
the Croatian loading changes. **From the July 2018 origins it departs, and the 36-month forecast gets worse.**

Level RMSE at 36 months, std version, percentage points:

| Series | Method | Origins up to Jun 2018 (43) | Origins from Jul 2018 (18) |
|---|---|---|---|
| `TOTAL` | Bai and Wang pre | 3.59 | 5.03 |
| `TOTAL` | Bai and Ng tall-wide | 3.58 | 5.81 |
| `TOTAL` | Bai and Ng re-estimation | 3.62 | 5.51 |
| `CP111` | Bai and Wang pre | 3.17 | 4.53 |
| `CP111` | Bai and Ng tall-wide | 3.18 | 7.61 |
| `CP111` | Bai and Ng re-estimation | 3.21 | 6.86 |

For `CP111` the origins up to June 2018 at h = 36 are 18 (without the windows containing January 2017).

**Why.** From the July 2018 origin the tall block reaches July 2021 and beyond, and contains the
2021–2022 inflation wave. There a second strong factor appears (the same regime change as in the Phase 1b
diagnostics). The wide block stops at the origin (2018–2019) and does not contain that factor. This shows
in the rotation diagnostics (`output/phase2_cv/bai_ng_diagnostics.csv`):

| std version, `TOTAL` | R² factor 1 | R² factor 2 | Canonical corr. 1 | Canonical corr. 2 |
|---|---|---|---|---|
| Origins up to Jun 2018 | 0.97 | 0.75 | 0.998 | 0.89 |
| Origins from Jul 2018 | 0.77 | 0.25 | 0.992 | 0.31 |

R²: (uncentred) regression of the tall control loadings on the wide ones, factor by factor.
Canonical correlations: between the two tall factors and the two wide factors, in the months up to the origin; they measure
whether the two PCAs see the same space, whatever the order or sign of the factors.

- The first factor always realigns (canonical correlation ≥ 0.99).
- The second does not: between November 2018 and December 2019 the second canonical correlation falls to
  0.05–0.30 (figure `output/phase2_cv/figures/bai_ng_canonical_correlation.png`). The lower it is, the more
  Bai and Ng departs from Bai and Wang (correlation −0.73 across origins for `TOTAL` and −0.66 for `CP111`, std).
- The second canonical correlation also falls before 2018: between October 2016 and February 2017
  (down to 0.58 for `CP111` and 0.60 for `TOTAL`) and in November–December 2017 (down to 0.18 for `TOTAL` and
  0.36 for `CP111`), against a median of 0.89–0.91 in the origins up to June 2018. The second
  division factor is therefore not very strong even far from 2021–2022; there, however, the drops last
  a few months and move the forecasts little (at 36 months Bai and Ng stays within 0.2 level points of
  Bai and Wang, usually within 0.06).
- **It is not a swap between the two factors**, which the rotation would correct: it is the second tall factor
  missing from the wide block. **Assumption C of Bai and Ng (strong factors in every block) does not hold** in these
  origins. The Croatian loading on that factor is poorly estimated and Bai and Ng underestimates the
  2021–2022 inflation: on average over the origins from July 2018, at 36 months, 0.6 level points below Bai and Wang for
  `TOTAL` and 2.2 for `CP111`.
- In the nostd version the second canonical correlation already falls from 2017 (0.4–0.6), but Bai and Ng stays
  close to Bai and Wang: without standardisation the factors explain little of Croatia and the Croatian loading
  is almost zero.

**For Phase 3.** In the actual application the wide block reaches December 2022 and already contains
2021–2022, so the CV is probably harsher on Bai and Ng than the final estimate. The same diagnostics
(tall-wide R² and canonical correlations) must be redone in Phase 3.

### RMSE and mean error on the level

RMSE (mean error, actual − forecast: positive = the method underestimates prices), percentage points.
`CP111` without the windows containing January 2017. Numbers from `output/phase2_cv/cv_rmse.csv` and `cv_errors.csv`
(script 08).

| Series | Version | Method | h = 1 | h = 12 | h = 36 |
|---|---|---|---|---|---|
| `TOTAL` | std | OLS benchmark | 0.26 (+0.06) | 0.92 (+0.70) | 3.93 (+3.43) |
| | | Bai and Wang pre | 0.23 (+0.08) | 1.06 (+0.87) | 4.07 (+3.81) |
| | | Bai and Ng tall-wide | 0.23 (+0.08) | 1.06 (+0.84) | 4.36 (+3.98) |
| | | Bai and Ng re-estimation | 0.23 (+0.08) | 1.07 (+0.87) | 4.26 (+3.93) |
| `TOTAL` | nostd | OLS benchmark | 0.26 (+0.06) | 0.92 (+0.70) | 3.93 (+3.43) |
| | | Bai and Wang pre | 0.26 (+0.07) | 1.11 (+0.53) | 5.87 (+4.55) |
| | | Bai and Ng tall-wide | 0.27 (+0.06) | 1.11 (+0.51) | 5.82 (+4.47) |
| | | Bai and Ng re-estimation | 0.26 (+0.07) | 1.11 (+0.53) | 5.85 (+4.53) |
| `CP111` | std | OLS benchmark | 0.37 (+0.01) | 1.19 (−0.20) | 2.15 (+0.18) |
| | | Bai and Wang pre | 0.34 (+0.08) | 1.15 (+0.51) | 3.91 (+3.23) |
| | | Bai and Ng tall-wide | 0.34 (+0.08) | 1.15 (+0.53) | 5.83 (+4.31) |
| | | Bai and Ng re-estimation | 0.34 (+0.08) | 1.17 (+0.52) | 5.36 (+4.07) |
| `CP111` | nostd | OLS benchmark | 0.37 (+0.01) | 1.19 (−0.20) | 2.15 (+0.18) |
| | | Bai and Wang pre | 0.33 (+0.07) | 1.17 (+0.39) | 6.34 (+4.50) |
| | | Bai and Ng tall-wide | 0.33 (+0.07) | 1.17 (+0.38) | 6.34 (+4.48) |
| | | Bai and Ng re-estimation | 0.33 (+0.07) | 1.17 (+0.38) | 6.34 (+4.49) |

All methods underestimate prices at 36 months (2021–2022 inflation). At 1 and 12 months Bai and Ng and
Bai and Wang are practically equal; re-estimation reduces the 36-month error relative to plain tall-wide,
as in the paper's simulations.
