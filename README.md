# Did the Euro Raise Prices in Croatia? A High-Dimensional Factor-Model Counterfactual

**Giulia De Caro · Silvia Lapetina · Sara Melindi · Maria Elena Quatrini**

Final project for *Machine Learning for Economists* (Prof. Matteo Barigozzi), University of Bologna, 2026.

📄 **Paper:** [`paper/De_Caro_Lapetina_Melindi_Quatrini_ML_Final_Essay.pdf`](paper/De_Caro_Lapetina_Melindi_Quatrini_ML_Final_Essay.pdf)

![Placebo in space for restaurants and cafés: Croatia ranks 1st of 15 countries](output/phase4_robustness/figures/placebo_space_cp111.png)

## Abstract

Croatia adopted the euro on 1 January 2023. What would its consumer prices have done without it? We build
this counterfactual from more than a thousand HICP sub-indices of 25 other EU countries, using three
factor-based methods (FarmTreat, Bai–Wang and Bai–Ng) and an OLS benchmark, which we compare in a rolling
cross-validation on the pre-euro years. We find no significant jump in the overall price level in January 2023,
but a large one in restaurant and café prices. Over 2023–2025 Croatian prices rise above the counterfactual,
but placebo tests do not allow us to attribute this to the euro. The evidence is more consistent with a
sector-specific effect at the changeover than with a large and persistent rise in the overall price level.

## Key results

| | Estimate | Evidence |
|---|---|---|
| **Overall HICP (`TOTAL`), impact in Jan 2023** | +0.41 p.p. (FarmTreat) | not significant (empirical p = 0.113) |
| **Restaurants and cafés (`CP111`), impact in Jan 2023** | **+2.82 p.p.** | larger than every cross-validation error (p = 0.016); confirmed by OLS benchmark and Bai–Wang; Croatia ranks **1st of 15** in the placebo in space |
| **Overall HICP, cumulative gap by Dec 2025** | +7.95 p.p. (FarmTreat) | not unusual in the placebo in space (Croatia 11th of 15); a similar average effect also appears in a placebo date in 2017 |

![FarmTreat estimate for the overall HICP: monthly and cumulative effect](output/phase3_estimation/figures/farmtreat_TOTAL.png)

## Methods

- **The problem:** 1,113 control series (ECOICOP groups × 25 countries), or 325 at the division level, but only
  216 pre-treatment months (Jan 2005 – Dec 2022). With more series than months, plain synthetic control or OLS
  breaks down, so we need high-dimensional methods.
- **Estimators:**
  - **FarmTreat** (Fan, Masini & Medeiros, 2022): factor model plus LASSO on the idiosyncratic components. This is the main method.
  - **Bai & Wang** (2026) and **Bai & Ng** (2021): factor-based counterfactuals.
  - **OLS benchmark**: the same item (`TOTAL` or `CP111`) in the 25 control countries.
- **Model selection:** rolling-origin cross-validation run only on pre-treatment data (61 origins, horizons up to
  36 months). It is used to choose the number of factors, the transformations and the method, and it gives the
  empirical null distribution of forecast errors.
- **Robustness:** placebo in time (fake adoption dates) and placebo in space (each of 14 other EU countries treated as if it had adopted the euro), plus a step-versus-ramp persistence check.
- **Pre-registration:** all modelling choices were fixed and committed *before* any estimate was produced.
  See commit [`075f64f`](../../tree/075f64fd9dee5cb71643ed6d896d0d7977a76c25) (choices frozen on 28 October 2026) and
  [`docs/pre_registered_choices.md`](docs/pre_registered_choices.md).
- **Data:** Eurostat HICP, monthly indices by ECOICOP v2 (`prc_hicp_minr`) and item weights (`prc_hicp_iw`),
  downloaded in October 2026.

## Repository structure

The same split by phase is used in `R/`, `docs/` and `output/`.

```
.
├── paper/                             # final paper (PDF)
├── R/                                 # full pipeline, scripts numbered 01–23 (20 is in Python)
│   ├── 00_setup.R, config.R           #   packages and shared parameters (dates, countries, k, CV)
│   ├── phase1_data/                   #   phase 1: download (01), checks (02), transformations (03), factor diagnostics (06)
│   ├── phase1_transformation_choices/ #   checks behind the transformation choices (04, 05)
│   ├── phase2_cv/                     #   phase 2: cross-validation, choice of k, minimum detectable effect (07–12)
│   ├── phase3_estimation/             #   phase 3: estimates (rho², Bai–Wang, Bai–Ng, OLS, FarmTreat, summary)
│   └── phase4_robustness/             #   phase 4: placebo in time (21) and in space (22, 23)
├── python/                            # seasonality and standardisation checks; step vs ramp (20)
├── data/raw/                          # original Eurostat downloads (never edited)
├── data/processed/                    # transformed data, ready for CV and estimation
├── output/                            # tables, CSVs and figures, one folder per phase
└── docs/                              # pre-registered choices, design document, notes and checks per phase
```

Start from [`docs/design_document.md`](docs/design_document.md) for the study design, and from
[`docs/pre_registered_choices.md`](docs/pre_registered_choices.md) for the choices fixed before the estimates.
Each folder in `R/` has a README describing its scripts, inputs and outputs.

## Reproducing the results

**Requirements:**
- R ≥ 4.2. `R/00_setup.R` installs the packages.
- Python 3 with `pandas`, `matplotlib` and `pyreadr`, for `python/`.

Run every script from the repository root. The full pipeline takes about 8 minutes (3.5 of them for the
cross-validation), plus the download time.

```r
source("R/00_setup.R")
source("R/phase1_data/01_download_hicp.R")        # skipped if data/raw/ is already populated
source("R/phase1_data/03_transform_data.R")
source("R/phase1_data/02_check_data.R")
source("R/phase1_data/06_factor_diagnostics.R")
source("R/phase1_transformation_choices/04_compare_levels.R")          # optional: checks behind the
source("R/phase1_transformation_choices/05_cv_dummies_standardisation.R") # transformation choices
#   python3 python/phase1_transformation_choices/seasonality_dummy_checks.py   (optional)
#   python3 python/phase1_transformation_choices/standardisation_checks.py     (optional)
# Phase 2, in this order: 07 -> 08 -> 10 -> 09 -> 11 -> 12
# Phase 3: 13 -> 14 -> 15 -> 16 -> 17 -> 18 -> 19 -> make_paper_tables_bai_wang.R,
#          then: python3 python/phase3_estimation/20_persistence.py
# Phase 4: 21 -> 22 -> 23
```

When re-run from scratch on `data/raw/`, the pipeline reproduces the committed files exactly. Eurostat revises
its series, so a fresh download may give slightly different numbers. The paper uses the October 2026
snapshot in `data/raw/`.

## From the paper to the files

Every table and figure in the paper can be traced to a script and an output file.

| In the paper | Script | Output |
|---|---|---|
| Tab. 1 (panels, N, N/T0) | `R/phase1_data/01_download_hicp.R` | `data/raw/counts.csv` |
| Tab. 2 (factor structure), §2.3 | `R/phase1_data/06_factor_diagnostics.R`; `python/phase1_transformation_choices/standardisation_checks.py` | `output/phase1_data/number_of_factors.csv`, `output/phase1_data/factor_diagnostics/1_*.csv`, `output/phase1_transformation_choices/seasonality_standardisation/standardisation.txt` |
| §2.2 (standardisation) | `python/phase1_transformation_choices/standardisation_checks.py` | `.../seasonality_standardisation/standardisation.txt` |
| Tab. 6 (cross-validation), choice of k | `R/phase2_cv/07`–`10` | `output/phase2_cv/tables/cv_table_{TOTAL,CP111}.tex`, `cv_rmse.csv`, `choose_k.csv` |
| Tab. 8 (impact in January 2023) | `R/phase3_estimation/19_headline_numbers.R` | `output/phase3_estimation/headline_numbers_summary.csv` |
| Tab. 9, Fig. 1 (FarmTreat, cumulative) | `R/phase3_estimation/18_farmtreat.R` | `output/phase3_estimation/farmtreat_{summary,monthly}.csv`, `figures/farmtreat_TOTAL.png` |
| Tab. 10, Fig. 2, App. C.3, Fig. 9 (Bai–Wang) | `R/phase3_estimation/14_bai_wang.R`, `make_paper_tables_bai_wang.R` | `output/phase3_estimation/bai_wang_{summary,monthly,coefficients}.csv`, `output/phase3_estimation/paper_bai_wang/` |
| Tab. 10, App. C.4 (Bai–Ng) | `R/phase3_estimation/13_rho_diagnostics.R`, `15_bai_ng.R` | `output/phase3_estimation/bai_ng_summary.csv`, `rho_diagnostics.csv`, `output/phase2_cv/bai_ng_diagnostics.csv` |
| Fig. 3 (step or ramp) | `python/phase3_estimation/20_persistence.py` | `output/phase3_estimation/figures/persistence_TOTAL.png` |
| Tab. 11 (placebo in time) | `R/phase4_robustness/21_placebo_time.R` | `output/phase4_robustness/placebo_time_summary.csv` |
| §6.2, Fig. 4 (placebo in space, `TOTAL`) | `R/phase4_robustness/22_placebo_space.R` | `output/phase4_robustness/placebo_space_summary.csv`, `figures/placebo_space.png` |
| §6.3, Fig. 5 (placebo in space, `CP111`) | `R/phase4_robustness/23_placebo_space_cp111.R` | `output/phase4_robustness/placebo_space_cp111_summary.csv`, `figures/placebo_space_cp111.png` |
| Tab. 12, Tab. 14 (non-standardised version) | `18_farmtreat.R`, `14_bai_wang.R`, `15_bai_ng.R` | `farmtreat_{summary,lasso}.csv`, `bai_wang_summary.csv`, `bai_ng_summary.csv` |
| Tab. 13, Fig. 8 (OLS benchmark) | `R/phase3_estimation/17_benchmark_ols.R` | `output/phase3_estimation/benchmark_ols_summary.csv`, `figures/benchmark_ols_TOTAL.png` |
| App. A (seasonality, January 2017, standardisation) | `R/phase1_transformation_choices/05_cv_dummies_standardisation.R`, `python/phase1_transformation_choices/` | `docs/phase1_transformation_choices/seasonality_dummy_checks.md`, `standardisation.txt` |
| App. B (fit, residuals, regime; Fig. 6 and 7) | `R/phase1_data/02_check_data.R`, `06_factor_diagnostics.R` | `output/phase1_data/data_checks.csv`, `factor_diagnostics/` |

Small known differences between the paper text and the files, none of which affects the results, are listed in
[`docs/paper_vs_files_differences.md`](docs/paper_vs_files_differences.md).

## Citation

If you use this code or the results, please cite:

```bibtex
@misc{decaro2026euro,
  title  = {Did the Euro Raise Prices in Croatia? A High-Dimensional Factor-Model Counterfactual},
  author = {De Caro, Giulia and Lapetina, Silvia and Melindi, Sara and Quatrini, Maria Elena},
  year   = {2026},
  note   = {Final project, Machine Learning for Economists, University of Bologna},
  url    = {https://github.com/silvialapetinauni-lgtm/euro-croatia-price-counterfactual}
}
```

## License

- Code (`R/`, `python/`): [MIT License](LICENSE).
- Paper, figures and documentation: [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
- Data: © European Union, Eurostat, reused under the [Eurostat copyright policy](https://ec.europa.eu/eurostat/about-us/policies/copyright) (free reuse with attribution).
