# The euro in Croatia and consumer prices: replication package

Machine Learning for Economists, University of Bologna.
Authors: Sara Melindi, Maria Elena Quatrini, Giulia De Caro, Silvia Lapetina.

This package reproduces the results of the paper, from the raw Eurostat data to the placebo tests: cross-validation
(Table 6), main results (Tables 8-12 and 14), Bai-Wang figures, step-or-ramp figure and placebo figures. Some
appendix diagnostics (effective number of series, residual correlations, the OLS benchmark and FarmTreat figures)
are produced by the full project pipeline in the parent repository (`R/`, `python/`); see the table
"Dal paper ai file" in the main README.

Verified on 13 November 2026: a run from scratch (R 4.3.3, data.table 1.14.10, glmnet 4.1-8, 5 min 52 s)
reproduces every number of the paper listed below.

## How to run

From the folder that contains this file:

```
Rscript run_all.R
```

or, in R or RStudio with this folder as the working directory, `source("run_all.R")`. The four scripts in
`code/` run in one R session (about 6 minutes) and share the objects they create, so they must be run in
order. All results are printed in the console; the tables and figures of the paper are written to
`output/`.

Software: R (4.1 or later) with the packages `data.table` and `glmnet`. Results were produced with R 4.3.3,
data.table 1.14.10 and glmnet 4.1-8.

## Research question and design

Croatia adopted the euro in January 2023. We ask whether the changeover raised the level of Croatian
consumer prices (all-items HICP, `TOTAL`; secondary question: restaurants and cafés, `CP111`) relative to
a counterfactual without the euro. The counterfactual is built from the HICP sub-indices of 25 EU
countries (Bulgaria, which adopted the euro in 2026, is excluded): 1,113 series at the ECOICOP group
level and 325 at the division level, against 216 pre-treatment months (January 2005 - December 2022).
With more series than months we use four methods:

- **FarmTreat** (Fan, Masini and Medeiros, 2022): factors from the controls plus a lasso on the
  idiosyncratic components; main method for the impact and the cumulated effect;
- **Bai and Wang (2026)**: regression on the factors before and after the euro; systematic effect with
  analytical intervals;
- **Bai and Ng (2021)**: the counterfactual as a missing block of a panel (tall-wide imputation);
- **benchmark OLS**: the same item in the 25 donor countries.

The number of factors and the comparison of the methods come from a rolling-origin cross-validation on
the pre-treatment period only (61 fake adoptions between December 2014 and December 2019, each
forecasting 36 months). The post-treatment period runs from January 2023 to December 2025 (36 months).
Placebo tests: in time (fake adoption in January 2017) and in space (14 EU countries as fake treated
units).

## Data

`data/raw/hicp_minr_I25.rds`: monthly HICP indices from Eurostat (dataset `prc_hicp_minr`, ECOICOP
version 2, index 2025 = 100), downloaded in October 2026 with the R package `hicp`. To download the data
again, delete the file: the first script then installs `hicp` and downloads them (internet connection
needed). Eurostat revises its series, so a new download can give slightly different numbers.

## Code

| Script | Content |
|---|---|
| `run_all.R` | runs the four scripts below in one session |
| `code/01_data.R` | setup and parameters; data; monthly inflation; seasonal adjustment (Croatia: two blocks of monthly means estimated on the pre-treatment period only; controls: one set over the whole sample); standardised and non-standardised control panels; factor structure of the controls (appendix) |
| `code/02_cross_validation.R` | rolling cross-validation of all methods; errors on the price level at h = 1, 12, 36; choice of k; minimum detectable effect; CP111 with three seasonal adjustments (appendix) |
| `code/03_estimation.R` | rotation condition of Bai-Ng; Bai-Wang; Bai-Ng; benchmark OLS; FarmTreat; main results and robustness; step-or-ramp figure |
| `code/04_placebo.R` | placebo in time; placebo in space for TOTAL and for the impact on CP111 |

## Output

| File | Content |
|---|---|
| `output/tables/main_results.csv` | impact in January 2023 (TOTAL and CP111), cumulated effect in December 2023 and 2025, average effect over 36 months |
| `output/tables/robustness.csv` | robustness checks (point estimates) |
| `output/tables/cv_TOTAL.tex`, `cv_CP111.tex` | cross-validation results |
| `output/tables/mde_std.tex`, `mde_nostd.tex` | minimum detectable effect |
| `output/tables/bai_wang_TOTAL_std.tex`, `bai_wang_TOTAL_nostd.tex` | Bai-Wang results |
| `output/tables/seasonality_cp111.tex` | CP111 with three seasonal adjustments (appendix) |
| `output/tables/placebo_time.csv`, `placebo_space.csv` | placebo tests |
| `output/figures/step_or_ramp_TOTAL.png` | observed inflation, counterfactuals and cumulated effects |
| `output/figures/bai_wang_tau_std.png`, `bai_wang_tau_nostd.png` | Bai-Wang systematic effect and its decomposition |
| `output/figures/placebo_time.png`, `placebo_space.png`, `placebo_space_cp111.png` | placebo tests |
| `output/figures/k_choice_TOTAL.png` | CV RMSE as a function of k |
| `output/figures/scree_plot.png`, `eigenvalue_ratio.png` | factor structure of the controls (appendix) |

## Main numbers (TOTAL, standardised version)

| Result | Value |
|---|---|
| Number of factors chosen by the CV (PCR, FarmTreat) | k = 14 |
| Rotation condition of Bai-Ng | rho_2 = 0.998 |
| Impact in January 2023, FarmTreat | 0.41 points (t = 1.73, empirical p = 0.113) |
| Impact in January 2023, CP111, FarmTreat | 2.82 points (t = 8.44, empirical p = 0.016) |
| Average monthly effect, Bai-Wang | 0.113 pp (95% CI -0.009 to 0.236) |
| Average monthly effect, Bai-Ng | 0.113 pp (95% CI 0.021 to 0.205) |
| Cumulated effect, FarmTreat, December 2023 | 2.17 points (95% band 0.10 to 3.84) |
| Cumulated effect, FarmTreat, December 2025 | 7.95 points (95% band 5.72 to 9.38) |
| Placebo in time, FarmTreat impact | -0.43 points (p = 0.098) |
| Placebo in space, rank of Croatia | 11th of 15 (TOTAL); 1st of 15 (impact on CP111) |
