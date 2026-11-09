# The euro in Croatia and consumer prices: replication package

Machine Learning for Economists, University of Bologna.
Authors: Sara Melindi, Maria Elena Quatrini, Giulia De Caro, Silvia Lapetina.

This package reproduces all the results of the paper, from the raw Eurostat data to the placebo tests.
All the code is in R.

## Quick start

From the folder that contains this file:

```
Rscript run_all.R
```

The four scripts in `code/` run in order (about 5 minutes on a laptop). Every table and figure is written
to `output/`; the full log is in `output/run_all_log.txt`. The scripts can also be run one at a time, in
order, from the same folder: `Rscript code/01_data.R`, then `code/02_cross_validation.R`,
`code/03_estimation.R`, `code/04_placebo.R`.

**Software.** R (version 4.1 or later) with the packages `data.table` and `glmnet`, installed from CRAN by
`code/00_setup.R` if missing. Results were produced with R 4.3.3, data.table 1.14.10 and glmnet 4.1-8.

## Research question and design

Croatia adopted the euro in January 2023. We ask whether the changeover raised the level of Croatian
consumer prices (all-items HICP, `TOTAL`; secondary question: restaurants and cafés, `CP111`) relative to
a counterfactual without the euro. The counterfactual is built from the HICP sub-indices of 25 EU
countries (Bulgaria, which adopted the euro in 2026, is excluded): 1,113 series at the ECOICOP group
level and 325 at the division level, against 216 pre-treatment months (January 2005 - December 2022).
With more series than months we use high-dimensional methods:

- **FarmTreat** (Fan, Masini and Medeiros, 2022): factors from the controls plus a lasso on the
  idiosyncratic components; main method for the impact and the monthly path;
- **Bai and Wang (2026)**: regression on the factors before and after the euro; systematic effect with
  analytical intervals;
- **Bai and Ng (2021)**: the counterfactual as a missing block of a panel (tall-wide imputation);
- **benchmark OLS**: the same item in the 25 donor countries.

Model choices (number of factors, comparison of the methods) are made with a rolling-origin
cross-validation on the pre-treatment period only: 61 fake adoptions between December 2014 and December
2019, each forecasting 36 months. The post-treatment period runs from January 2023 to December 2025
(36 months). Placebo tests: in time (fake adoption in January 2017) and in space (14 EU countries as
fake treated units).

## Data

`data/raw/hicp_minr_I25.rds` contains the monthly HICP indices from Eurostat (dataset `prc_hicp_minr`,
ECOICOP version 2, index 2025 = 100) for the EU27, Norway, Iceland and Switzerland, downloaded in October
2026 with the R package `hicp`. The first script re-uses this file. To download the data again, delete
the file: the script then installs `hicp` and downloads the data (internet connection needed). Eurostat
revises its series, so a new download can give slightly different numbers from those in the paper.

Source: Eurostat, Harmonised Index of Consumer Prices (HICP), monthly data (index), `prc_hicp_minr`.

## Code

| Script | Content |
|---|---|
| `run_all.R` | runs the four scripts below in order |
| `code/00_setup.R` | packages, common parameters (dates, countries, number of factors, CV design), helper functions; sourced by every script |
| `code/01_data.R` | download; transformations (monthly log changes; Croatian seasonality removed with two blocks of monthly means estimated on the pre-treatment period only; controls deseasonalised, standardised or only centred); series counts; factor diagnostics (appendix) |
| `code/02_cross_validation.R` | rolling cross-validation: forecasts of all methods at the 61 origins, errors on the price level at h = 1, 12, 36, choice of k, CV tables, lasso selection, minimum detectable effect, CP111 with three seasonal adjustments (appendix) |
| `code/03_estimation.R` | rotation condition of Bai-Ng; Bai-Wang (with the tables and figures of its section); Bai-Ng; benchmark OLS; FarmTreat; the three summary numbers; step-or-ramp figure |
| `code/04_placebo.R` | placebo in time; placebo in space for TOTAL and for the impact on CP111 |

Each script is a sequence of steps; each step is a function (`step_cv_forecasts`, `step_farmtreat`, ...)
preceded by a comment describing what it does, what it reads and what it writes, and the steps are run
at the end of the script. Steps that estimate a model first check their own computations (for example,
that with the pre-treatment period ending in December 2019 they reproduce exactly the forecasts of the
last cross-validation origin, or that replacing the Croatian data after 2022 with random numbers leaves
the counterfactual unchanged) and stop if a check fails.

## Where the results are

| Result | File |
|---|---|
| Impact in January 2023, TOTAL and CP111 | `output/estimation/main_results.csv` |
| Average effect over 36 months (Bai-Wang, Bai-Ng) | `output/estimation/main_results.csv` |
| Cumulated effect of FarmTreat, December 2023 and 2025 | `output/estimation/main_results.csv` |
| Monthly and cumulated paths (TOTAL; CP111 in the appendix) | `output/estimation/cumulated_paths.csv`, `farmtreat_monthly.csv` |
| Step or ramp (figure) | `output/estimation/figures/step_or_ramp_TOTAL.png` |
| Bai-Wang section: tables and figures | `output/estimation/bai_wang_paper/` |
| Robustness (k = 1, constant only, non-standardised version, Bai-Ng on the group panel) | `output/estimation/*_summary.csv` |
| Rotation condition of Bai-Ng | `output/estimation/rotation_diagnostics.csv`, `bai_ng_rotation.csv` |
| Cross-validation: RMSE, choice of k, tables, minimum detectable effect | `output/cv/` (`cv_rmse.csv`, `k_choice.csv`, `tables/`) |
| CP111 with three seasonal adjustments (appendix) | `output/cv/tables/seasonality_cp111.csv` and `.tex` |
| Factor diagnostics (appendix) | `output/data/factor_diagnostics/` |
| Placebo in time | `output/placebo/placebo_time_summary.csv`, `figures/placebo_time.png` |
| Placebo in space, TOTAL | `output/placebo/placebo_space_summary.csv`, `figures/placebo_space.png` |
| Placebo in space, impact on CP111 | `output/placebo/placebo_space_cp111_summary.csv`, `figures/placebo_space_cp111.png` |

### Main numbers (TOTAL, standardised version, data downloaded in October 2026)

| Result | Value |
|---|---|
| Number of factors chosen by the CV (PCR, FarmTreat) | k = 14 |
| Rotation condition of Bai-Ng | rho_1 = 0.999, rho_2 = 0.998 |
| Impact in January 2023, FarmTreat | 0.41 points (t = 1.73, empirical p = 0.113) |
| Impact in January 2023, CP111, FarmTreat | 2.82 points (t = 8.44, empirical p = 0.016) |
| Average monthly effect, Bai-Wang | 0.113 pp (95% CI -0.009 to 0.236) |
| Average monthly effect, Bai-Ng | 0.113 pp (95% CI 0.021 to 0.205) |
| Cumulated effect, FarmTreat, December 2023 | 2.17 points (95% band 0.10 to 3.84) |
| Cumulated effect, FarmTreat, December 2025 | 7.95 points (95% band 5.72 to 9.38) |
| Placebo in time, FarmTreat impact | -0.43 points (p = 0.098) |
| Placebo in space, rank of Croatia (TOTAL) | 11th of 15 (p = 0.733) |
| Placebo in space, rank of Croatia (impact on CP111) | 1st of 15 (p = 0.067) |
