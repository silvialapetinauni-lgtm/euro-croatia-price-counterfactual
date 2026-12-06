# Checks of `08_cv_errors.R` (Phase 2, step 2.4, first part) — 25 October 2026

Script: [`R/phase2_cv/08_cv_errors.R`](../../R/phase2_cv/08_cv_errors.R); file format in
[`R/phase2_cv/README.md`](../../R/phase2_cv/README.md). Input: `output/phase2_cv/cv_forecasts.csv.gz`
(script 07, unchanged). The numbers below come from `output/phase2_cv/checks_cv_errors.txt`,
which the script rewrites at every run.

| # | Check | Outcome |
|---|---|---|
| 0 | The script runs from start to finish without manual intervention | **OK** — `Rscript R/phase2_cv/08_cv_errors.R`, less than a second |
| 1 | Origins used: `TOTAL` 61 / 61 / 61, `CP111` 60 / 49 / 36 at h = 1 / 12 / 36 | **OK** |
| 2 | `CP111`: no error used has January 2017 among the first h forecast months | **OK** — see below |
| 3 | RMSEs of the std version equal to design document v2.14 (second decimal place) | **OK** — 18 numbers out of 18 |
| 4 | Relative RMSE of the benchmark = 1 | **OK** |

## Error on the level

The monthly changes are `100 · Δlog P`. Summing the first h gives how much the price has risen
(in logs, i.e. approximately in %) since the origin. Forecast and actual start from the same level at the origin,
so `sum(actual − forecast)` over the first h months is the percentage gap between the actual and the
forecast price after h months. The seasonal means cancel out: going back to the level they are added back equally
to both.

## 2. January 2017 for `CP111`

The filter uses the `month` column: an error at horizon h is excluded if January 2017 is among the
forecast months 1..h of that origin. The excluded origins are:

| h | Excluded origins | How many | Remaining |
|---|---|---|---|
| 1 | Dec 2016 | 1 | 60 |
| 12 | Jan 2016 – Dec 2016 | 12 | 49 |
| 36 | Dec 2014 – Dec 2016 | 25 | 36 |

In `cv_errors.csv` the excluded rows stay, with `used = FALSE`, so they can be inspected.

## 3. Comparison with design document v2.14 (std version, RMSE on the level, percentage points)

| Series | Method | k | h = 1 | h = 12 | h = 36 | Design document | Relative RMSE (h = 1 / 12 / 36) |
|---|---|---|---|---|---|---|---|
| `TOTAL` | OLS benchmark | — | 0.263 | 0.918 | 3.931 | 0.26 / 0.92 / 3.93 | 1 / 1 / 1 |
| `TOTAL` | Bai and Wang pre (divisions) | 2 | 0.232 | 1.063 | 4.072 | 0.23 / 1.06 / 4.07 | 0.88 / 1.16 / 1.04 |
| `TOTAL` | PCR (groups) | 14 | 0.238 | 0.414 | 0.900 | 0.24 / 0.41 / 0.90 | 0.91 / 0.45 / 0.23 |
| `CP111` | OLS benchmark | — | 0.367 | 1.191 | 2.148 | 0.37 / 1.19 / 2.15 | 1 / 1 / 1 |
| `CP111` | Bai and Wang pre (divisions) | 2 | 0.336 | 1.149 | 3.909 | 0.34 / 1.15 / 3.91 | 0.92 / 0.96 / 1.82 |
| `CP111` | PCR (groups) | 14 | 0.332 | 1.242 | 2.709 | 0.33 / 1.24 / 2.71 | 0.91 / 1.04 / 1.26 |

`CP111` with two-block seasonality, without the windows containing January 2017. FarmTreat at k = 14 is
in `cv_rmse.csv` (for `TOTAL` 0.239 / 0.411 / 0.893, as in the report of script 07).

## Figure

![12-month error by origin](../../output/phase2_cv/figures/error_h12_by_origin.png)

`output/phase2_cv/figures/error_h12_by_origin.png`: `TOTAL`, std version, error at h = 12 by
origin (actual − forecast; positive = prices rose more than forecast).

- The benchmark and Bai and Wang pre almost always err on the same side (positive error, on average
  +0.9 / +1.1 points in the 2014–2016 origins): they underestimate Croatian prices. PCR at k = 14 is
  centred on zero.
- In the 2019 origins (which at h = 12 forecast 2020) PCR errs in the other direction
  (down to −1 point: Croatian prices rose less than forecast in 2020). The benchmark and Bai and Wang err
  less there. The deterioration of the last origins shows mostly at h = 36, which reaches
  2022: for the Dec 2019 origin the 36-month error is 9.5 points for the benchmark, 7.8 for Bai and
  Wang pre and 1.0 for PCR.

## Notes for the following steps

1. **k on the edge of the grid.** The k that minimises the RMSE is 20 (the maximum of `cv_k_max`) in many
   cases: `TOTAL` nostd at h = 12 and 36, `CP111` std at all h. For `TOTAL` std the minimum is at k = 14
   (h = 12 and 36). The group rule chooses k on `TOTAL` at h = 12 only (step 2.5), so in the
   std version the grid is enough; in nostd it is not. **Update (step 2.5):** grid extended to 40; the
   nostd minimum of `TOTAL` at h = 12 is at k = 21 (`docs/phase2_cv/checks_10_choose_k.md`).
2. **`CP111`: no method beats the benchmark at 36 months** with two-block seasonality (PCR k = 14:
   relative RMSE 1.26; Bai and Wang 1.82). With k = 20 PCR would beat the benchmark at 12 months (0.83) but
   not at 36 (1.12). The seasonality decision of step 2.7 remains open.
3. **Non-standardised version, `TOTAL`, k = 14:** PCR beats the benchmark at 12 months (0.86 against
   0.92) but not at 36 (4.29 against 3.93). The std version is much better at 12 and 36 months.
4. **Bai and Ng** (25 October): it is now in the forecasts file (`BaiNg_tw`, `BaiNg_reest`) and therefore also
   in `cv_errors.csv` and `cv_rmse.csv`. In the script only the expected number of rows changed, which since step 2.5 is computed from `cv_k_max`; the
   checks 1–4 all stay OK. Results in the report of script 07, section "Bai and Ng".
