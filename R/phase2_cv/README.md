# Phase 2 — Rolling cross-validation

Scripts of the rolling-origin cross-validation on the pre-treatment period only
(initial window 120 months, horizon 36, 61 origins) and of the out-of-sample comparison of the methods
(design document, Sec. 10; outline, Phase 2).

Methods compared, each on its own panel:

| Method | Panel of controls | k |
|---|---|---|
| OLS benchmark | same item in the 25 countries (`benchmark/`) | — |
| Bai and Wang (pre-period part) | divisions | 2 |
| PCR and FarmTreat (lasso with BIC) | groups | chosen by the CV (RMSE of `TOTAL` at h = 12; it was 14 in design document v2.8) |
| Bai and Ng tall-wide, with and without re-estimation | divisions | 2 |

Everything in two versions, standardised controls (main) and non-standardised controls (comparison),
with the same rule for k. `CP111` uses the same k as `TOTAL`.

Input: the `*_raw_inflation` files in `data/processed/croatia/`, `data/processed/controls_*/` and
`data/processed/benchmark/` (seasonal means and standardisation are recomputed in every window)
and `data/processed/support/calendar`.
Output: `output/phase2_cv/`, with the errors saved origin by origin (not only the average RMSE).
Numbering: from `07_` onwards. The final choices are in `docs/pre_registered_choices.md`.

The starting point was `R/phase1_transformation_choices/05_cv_dummies_standardisation.R` (loop over the
61 origins, two versions, PCR and FarmTreat). Its `lasso_bic` called `glmnet` without
`standardize = FALSE`, so in the non-standardised version the lasso was standardised anyway:
fixed in `07_cv_forecasts.R` (`standardize = standardize`).

## Scripts

| Script | What it does | Output |
|---|---|---|
| `07_cv_forecasts.R` | steps 2.1–2.3 (Giulia): rolling scheme, forecasts of the OLS benchmark, Bai and Wang pre, PCR and FarmTreat (k = 1..`cv_k_max`, 40 since step 2.5), standardised and non-standardised versions; Bai and Ng tall-wide, without and with re-estimation (Silvia). About 3.5 minutes. The canonical correlation figure shows the 0.71 threshold of the rule for the final estimate (`pre_registered_choices.md`, section 2) | `output/phase2_cv/cv_forecasts.csv.gz` (+ `.rds`), `lasso_selection_cv.csv` (+ `.rds`), `bai_ng_diagnostics.csv`, `figures/bai_ng_canonical_correlation.png`, `checks_cv.txt`; report in `docs/phase2_cv/checks_07_cv_forecasts.md` |
| `08_cv_errors.R` | step 2.4, first part (Silvia): error on the level at h = 1, 12, 36 origin by origin, January 2017 filter for `CP111`, RMSE and RMSE relative to the benchmark, figure of the 12-month error. Less than a second | `output/phase2_cv/cv_errors.csv`, `cv_rmse.csv`, `figures/error_h12_by_origin.png`, `checks_cv_errors.txt`; report in `docs/phase2_cv/checks_08_cv_errors.md` |
| `09_cv_table.R` | step 2.4, second part (Silvia): final CV table in the format of Table 24 of the design document (benchmark RMSE, relative RMSE and mean error for the other methods; std and nostd; h = 1, 12, 36; PCR and FarmTreat with the k chosen by script 10, one per version), on all origins and on those up to June 2018. A few seconds | `output/phase2_cv/tables/cv_table.csv`, `cv_table_numbers.csv`, `cv_table_<series>[_to_jun2018].tex`; report in `docs/phase2_cv/checks_09_cv_table.md` |
| `10_choose_k.R` | step 2.5 (Silvia): choice of k for PCR and FarmTreat (minimum of the `TOTAL` RMSE at h = 12, separately in std and nostd); plot of the curves; robustness k ± 1. Result: k = 14 (std), k = 21 (nostd). A few seconds | `output/phase2_cv/choose_k.csv`, `figures/choose_k_TOTAL.png`; report in `docs/phase2_cv/checks_10_choose_k.md` |
| `11_lasso_mde.R` | step 2.6 (Silvia): FarmTreat lasso at the chosen k (origins with a selection, selected series with readable names, FarmTreat − PCR difference) and minimum detectable effect = 2.8 × RMSE (Table 27 of the design document; Bai and Ng on all origins and on those up to June 2018). A few seconds | `output/phase2_cv/tables/lasso_summary.csv`, `lasso_series.csv`, `mde.csv`, `mde_std.tex`, `mde_nostd.tex`, `lasso_series_std.tex`; report in `docs/phase2_cv/checks_11_lasso_mde.md` |
| `12_seasonality_cp111.R` | step 2.7 (Silvia): CV of `CP111` with three seasonality treatments (two blocks, one set of means, one set + 2013 step), all methods at the chosen k, for the group decision in `docs/pre_registered_choices.md`. It reads data and functions from script 07 without rerunning its loop; with two blocks it recovers exactly the forecasts of script 07. About 1 minute | `output/phase2_cv/tables/seasonality_cp111.csv`, `seasonality_cp111.tex` |

Run order: 07 → 08 → 10 → 09 → 11 → 12 (script 09 reads the k chosen by script 10; scripts 11 and 12 read the files of 07, 08 and 10). The choices, approved by the group on 28 October 2026 before the estimates (tag `pre-registration-2026-10-28`), are in `docs/pre_registered_choices.md`.

```r
source("R/phase2_cv/07_cv_forecasts.R")      # or: Rscript R/phase2_cv/07_cv_forecasts.R
source("R/phase2_cv/08_cv_errors.R")         # after 07: reads cv_forecasts.csv.gz
source("R/phase2_cv/10_choose_k.R")          # after 08: reads cv_rmse.csv, chooses k
source("R/phase2_cv/09_cv_table.R")          # after 10: reads cv_errors.csv and choose_k.csv
source("R/phase2_cv/11_lasso_mde.R")         # after 10: lasso at the chosen k and minimum detectable effect
source("R/phase2_cv/12_seasonality_cp111.R") # after 10: CP111 with three seasonality treatments
```

Parameters in `R/config.R`: `cv_initial_window` (120), `cv_horizon` (36), `cv_k_max` (40; it was 20 up to step 2.5),
`k_bai_wang` (2), `donor_countries`, `last_pre`.

### What `07_cv_forecasts.R` does

For each of the 61 origins o (last estimation month, from Dec 2014 to Dec 2019) and for each of the two
versions, everything is recomputed from scratch:

1. **Croatia** (`HR_TOTAL`, `HR_CP111`, never standardised): two-block seasonal means
   (2005–2012 and from 2013) computed on the months up to o only; for `CP111` January 2017 is excluded from
   the mean of the Januaries and, if it falls in the estimation window, an impulse enters the regression (it is
   0 in the forecast). In the first origins the second block has only 2 years.
2. **Controls** (groups and divisions): one set of 12 seasonal means and standardisation (or only
   centring) over the months up to o + 36; PCA over the same months. **Benchmark**: same seasonal
   means, never standardised.
3. **Regressions** over months 1..o, forecast of months o+1..o+36:
   - `OLS_benchmark`: Croatian y on an intercept + the same item in the 25 countries (`TOTAL` from
     `benchmark_TOTAL_raw_inflation`, `CP111` from the `*_CP111` columns of the groups);
   - `BaiWang_pre`: y on an intercept + 2 division factors (fixed k, the Bai and Ng criterion
     is not recomputed);
   - `PCR`: y on an intercept + k group factors, k = 1..`cv_k_max` (40);
   - `FarmTreat`: PCR + lasso of the Croatian residual on the idiosyncratic residuals of the controls
     (`Z − F Λ'` with the same k factors), penalty chosen with the BIC (at most n/4 series);
     `glmnet(..., standardize = standardize)`.
   For `CP111` the January 2017 impulse enters all methods (same y for all).
4. **Bai and Ng** (Silvia, function `bai_ng`; design document Sec. 9.4), divisions, k = 2:
   - `BaiNg_tw`: the PCA of the controls over months 1..o+36 (tall block, the same as Bai and Wang) gives the
     factors; a PCA over months 1..o of controls + Croatia (wide block) gives the Croatian loading;
     a rotation H (loadings of the tall controls regressed on the wide ones) realigns them. Croatia
     is treated like the controls (standardised with mean and sd up to the origin in the std version,
     only centred in nostd), then brought back to percentage points; the intercept sets the mean
     of the Croatian residual in the pre-period to zero.
   - `BaiNg_reest`: the missing Croatian cells are filled with `BaiNg_tw`, a PCA is redone on the full
     panel and the Croatian common component is recomputed.
   - `CP111`: January 2017, if it falls in the estimation window, is a missing cell (out of the wide block, filled
     in the re-estimation), the equivalent of the impulse.
   - Rotation diagnostics by origin in `bai_ng_diagnostics.csv` (see below). Results and
     interpretation in the report, section "Bai and Ng".

### Format of `output/phase2_cv/cv_forecasts.csv.gz`

One row per origin × series × method × k × version × forecast month
(61 × 2 × 84 × 2 × 36 = 737,856 rows; 84 = OLS + Bai and Wang + 2 Bai and Ng + 40 PCR + 40 FarmTreat). The `.rds` has the same content at full precision
(in the `.csv.gz` forecast and actual are rounded to 6 decimals). The csv is gzip-compressed (about 55 MB
uncompressed, above the 50 MB threshold at which GitHub warns): in R read it with
`data.table::fread("output/phase2_cv/cv_forecasts.csv.gz")` (needs the `R.utils` package) or with
`read.csv(gzfile(...))`; outside R just decompress it (`gunzip -k`).

| Column | Content |
|---|---|
| `origin` | 1..61 |
| `origin_date` | last month of the estimation window (2014-12-01 … 2019-12-01) |
| `series` | `TOTAL` or `CP111` |
| `method` | `OLS_benchmark`, `BaiWang_pre`, `PCR`, `FarmTreat`, `BaiNg_tw`, `BaiNg_reest` |
| `panel` | `benchmark`, `divisions`, `groups` |
| `k` | number of factors (empty for the OLS; 2 for Bai and Wang and Bai and Ng; 1..40 for PCR and FarmTreat) |
| `version` | `std` (standardised controls, main) or `nostd` (only centred) |
| `h` | horizon, 1..36 |
| `month` | forecast month (`origin_date` + h months) |
| `forecast` | forecast deseasonalised monthly change, percentage points |
| `actual` | observed deseasonalised monthly change (with the seasonal means of that origin) |

**Error on the price level** (design document Sec. 10): `e_h = cumsum(actual − forecast)` along h,
within each origin × series × method × k × version (the seasonal means cancel out). The RMSE at
h = 1, 12, 36 is the square root of the mean over the 61 origins of `e_h²`.

For `CP111` the origins before January 2017 have January 2017 (VAT) among the forecast months, with
`actual` containing the jump: to exclude them, filter the origin × h combinations with
`month == 2017-01-01` within the first h months (in design document v2.8 the windows without January 2017 were reported).

### Format of `output/phase2_cv/lasso_selection_cv.csv`

One row per origin × series × k × version (FarmTreat): `origin`, `origin_date`, `series`, `k`,
`version`, `lambda` (penalty chosen by the BIC), `n_selected`, `selected_series` (ids
`COUNTRY_ITEM` separated by `;`, empty if the lasso selects nothing).

### Format of `output/phase2_cv/bai_ng_diagnostics.csv`

One row per origin × series × version (244 rows): `origin`, `origin_date`, `series`, `version`,
`r2_f1`, `r2_f2` (uncentred R² of the regression of the tall control loadings on the wide ones,
per factor), `cc1`, `cc2` (canonical correlations between the tall and the wide factors over the observed Croatian
months up to the origin: close to 1 if the two PCAs see the same space). A low `cc2` means
that the second factor of the tall block does not exist in the wide block (Assumption C of Bai and Ng). Figure:
`output/phase2_cv/figures/bai_ng_canonical_correlation.png`. Redone in Phase 3 (`13_rho_diagnostics.R`).

### Format of `output/phase2_cv/cv_errors.csv` (script 08)

One row per origin × series × method × k × version × h, with h = 1, 12, 36
(61 × 2 × 84 × 2 × 3 = 61,488 rows).

| Column | Content |
|---|---|
| `origin` … `version` | as in `cv_forecasts.csv.gz` |
| `h` | 1, 12 or 36 |
| `month_h` | last forecast month (`origin_date` + h months) |
| `err_level` | error on the level after h months: sum of the first h `actual − forecast`, percentage points (positive = prices rose more than forecast) |
| `vat_2017` | `TRUE` if January 2017 is among the first h forecast months |
| `used` | `TRUE` if the error enters the RMSE: always for `TOTAL`, only with `vat_2017 = FALSE` for `CP111` |

### Format of `output/phase2_cv/cv_rmse.csv` (script 08)

One row per series × method × k × version × h (1,008 rows): `series`, `method`, `panel`, `k`,
`version`, `h`, `n_origins` (61 for `TOTAL`; 60 / 49 / 36 for `CP111`), `rmse` (square root of the mean
of `err_level²` over the origins used), `rmse_rel` (`rmse` divided by the OLS benchmark RMSE with the same
series, version and h; below 1 the method beats the benchmark).

### Format of `output/phase2_cv/tables/` (script 09)

- `cv_table_numbers.csv`: one row per sample (`all`, `to_jun2018`) × series × method × version
  × h, with `n_origins`, `rmse`, `mean_error` (mean of `err_level`, actual − forecast) and `rmse_rel`. Only
  the chosen k for PCR and FarmTreat.
- `cv_table.csv`: the same cells as the LaTeX table (`"0.45 (-0.05)"`: RMSE for the benchmark, relative
  RMSE for the other methods, mean error in brackets), one row per sample × series × method,
  columns `std_h1` … `nostd_h36`.
- `cv_table_TOTAL.tex`, `cv_table_CP111.tex` and the `_to_jun2018` versions: `booktabs` tables
  (they need the `booktabs` and `float` packages).

### Format of the script 11 files (`output/phase2_cv/tables/`)

- `lasso_summary.csv`: one row per series × version, at the chosen k: `origins_with_selection` and
  `origin_share` (out of 61), `series_per_origin_min/max` (when the lasso selects something),
  `diff_mean_abs_month` (mean over origins and months of |FarmTreat − PCR|, points per month; also
  `_if_selection`, only in the origins with a selection), `diff_lev_h12/h36_mean_abs` and `_max_abs` (on the
  level, sum of the first h months).
- `lasso_series.csv`: one row per series × version × selected series: `id` (`COUNTRY_ITEM`), `name`
  (country + ECOICOP v2 group, official English name), `origins` and `origin_share`.
- `mde.csv`: one row per version × series × method × sample (`all`, `to_jun2018`) × h:
  `n_origins`, `rmse`, `mde` (= 2.8 × `rmse`, points on the level), `mde_per_month` (= `mde` / h).

### Format of `output/phase2_cv/tables/seasonality_cp111.csv` (script 12)

One row per version × seasonality treatment (`variant`: `two_blocks`, `one_set`, `one_set_step`) × method × h (1, 12, 36),
`CP111` only, PCR and FarmTreat at the chosen k: `k`, `n_origins` (60 / 49 / 36, without the windows containing January
2017), `rmse`, `mean_error` (actual − forecast, on the level), `rmse_rel` (relative to the benchmark with the same
seasonality treatment).
