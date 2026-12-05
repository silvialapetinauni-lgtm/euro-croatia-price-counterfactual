# Final review of the project (7 November 2026)

> **Historical document.** This review was carried out once the project was finished, before submission. It
> originally also listed corrections to the draft paper; those were made before submission and the final paper
> is in `paper/`, so that part is omitted here. The reproducibility part (sections 2–3) is still valid.

Complete check of the repository at the end of the project: data, code, results and documents.
No estimate and no choice in `docs/pre_registered_choices.md` was changed.

## 1. In short

- **Reproducibility: passed.** All scripts (02–06, 04–05, 07–23, `20_persistence.py`,
  `make_paper_tables_bai_wang.R`) rerun from scratch on the data in `data/raw/`, in order: no errors, all
  internal checks passed, **all CSV and RDS files identical to the committed ones** (only the run dates
  in the `checks_*.txt` files and a few PNGs change, because of font rendering). Details in section 2.
- **Data: no problems.** 252 months, 1,113 groups and 325 divisions with no missing values, 49 dropped series
  documented, no Croatian information after December 2022 (or after the origin, in the CV) in the estimates.
- **Code: correct and well checked.** Every Phase 3 estimate recovers the CV exactly with a fake
  date (differences ≤ 1.4·10⁻¹⁵); the "random Croatian post period" checks give zero difference.
- **Verifiable pre-registration:** the tag `pre-registration-2026-10-28` (commit `075f64f`) precedes all the
  estimates; sections 9, 10 and 11 of `pre_registered_choices.md` were committed before the
  corresponding scripts (commits `8730b9a` → `c646048`, `a34f85b` → `6bdd627`, `2ee1fa9` → `ea726b8`).
- **A method point for the paper** (section 4.1): the average effect of Bai and Wang and of Bai and Ng
  (0.113 per month) has the same size as their average out-of-sample bias in the CV (0.106–0.109
  per month) and as the 2017 placebo (0.099). It is the simplest way to explain why it should not be attributed
  to the euro.

## 2. Reproducibility

Environment: R 4.5 (packages `data.table`, `glmnet`, `sandwich`), Python 3 (`pandas`, `matplotlib`,
`pyreadr`). The download script `01_download_hicp.R` was not rerun (it needs the `hicp` package
and the network): the run started from the files in `data/raw/`.

| Script | Outcome | Differences from the committed files |
|---|---|---|
| `03_transform_data.R` | OK, 17/17 checks | none (all files in `data/processed/` identical) |
| `02_check_data.R` | OK, 30/30 checks | none (from 9 November there are 29 checks: see section 5) |
| `06_factor_diagnostics.R` | OK | none |
| `04_compare_levels.R` | OK | the output folder `output/phase1_transformation_choices/levels/` was not in the repository: added |
| `05_cv_dummies_standardisation.R` | OK | none |
| `07_cv_forecasts.R` (3.5 minutes) | OK, checks 2–8 | **none**: 737,856 identical forecasts (`.csv.gz` and `.rds`) |
| `08`–`12` | OK | none (only the date in the check files and the PNG of the choice of k) |
| `13`–`19` | OK, all checks passed | none |
| `20_persistence.py` | OK | none |
| `21`–`23` | OK, all checks passed | none |
| `make_paper_tables_bai_wang.R` | OK | none |

The only differences in the text files are the run date, the print format of the most recent
version of `data.table` (`Key:` lines and column types) and some numerical differences of the order
of 10⁻¹⁴ in the checks (for example 1.17·10⁻¹⁴ instead of 5.55·10⁻¹⁷), due to a different linear
algebra library. These regenerated files were not committed: the repository stayed as it was.

## 3. Data and code: what was checked

**Data.** Single source (`prc_hicp_minr`, ECOICOP v2, base 2025 = 100); completeness by country × item; 49 group
series dropped with the reason (`series_dropped.csv`); Croatian two-block transformations with
pre-period-only means; controls standardised over 2005–2025 (they are untreated). The `.csv` and `.rds` files in
`data/processed/` contain the same data (the `.rds` files are for R, the `.csv` files for Python and for reading):
they are not useless duplicates.

**Information leaks.** In the CV the Croatian means use only the months up to the origin, the controls at
most up to December 2022 (check 8 of `07`); in the final estimates Croatia enters only through the pre-period
("random post period" checks of `15` and `17`, difference 0).

**Implementation of the methods.** Reviewed `07` (PCA, lasso with BIC and explicit `standardize`, Bai and Ng
tall-wide and re-estimation), `14` (Newey and West HAC with L = 4 / 3 / 4, variance of Proposition 1 with the
factor term, Chow, intercept only), `15` (two-term variance of section 7.2), `18`
(FarmTreat and blocks), `21`–`23` (placebos). Formulas consistent with `pre_registered_choices.md` and with the papers; the scripts
stop if a check fails. No bugs found.

**Minor points (they change no number).**
- `R/utils.R`: three functions never used by any script → removed.
- `R/config.R`: `last_pre_anticipation` and `excluded_aggregates` are not used. Left with a comment, so as not
  to change the output of `02`.

## 4. Method points to make in the text

### 4.1 The average effect of Bai and Wang and Bai and Ng is their known bias

The Bai and Wang average effect is the post-period mean of (observed − pre counterfactual), i.e. the
cumulative error at 36 months divided by 36: it is exactly the quantity the CV measures. In the CV (`TOTAL`, std, 61
origins) the mean error at 36 months is +3.81 points for Bai and Wang and +3.93 for Bai and Ng with re-estimation, i.e.
**0.106 and 0.109 per month**; for FarmTreat +0.24, i.e. 0.007 per month.

| Method | Mean bias in the CV (per month) | 2017 placebo | Actual estimate 2023–2025 |
|---|---|---|---|
| Bai and Wang | 0.106 | 0.099 | 0.113 |
| Bai and Ng (re-estimation) | 0.109 | 0.099 | 0.113 |
| FarmTreat | 0.007 | −0.005 | 0.221 |

The 2-factor model underestimates `TOTAL` by about 0.1 points per month **in every period**: its "average
effect" in 2023–2025 has the same size. The HAC intervals (p = 0.070 and 0.016) do not contain this
bias, because they only measure the noise around a model that is assumed correct: *"The average effect of
Bai and Wang and Bai and Ng (0.113 pp/month) is of the same size as their average out-of-sample bias in the
cross-validation (0.106–0.109 pp/month) and as their placebo estimate in 2017 (0.099): it reflects the known
downward bias of the two-factor counterfactual for the overall index, not the euro."* It changes no choice:
it is a reading of numbers already produced.

### 4.2 FarmTreat block inference

The 181 blocks use the **in-sample** pre-period residuals, which are somewhat smaller than out-of-sample
errors. The comparison with the CV shows that this matters little here: the half-width of the band at 36 months (about
1.8 points) is close to 1.96 × the CV RMSE at 36 months (1.96 × 0.90 = 1.77). The real problem is another one, and
applies to both measures: both assume that 2023–2025 resembles 2005–2022 (H2). The placebo
in space is the only check that uses 2023–2025, and it is the one showing that deviations of 8–11 points
are common. This is how the reading of the cumulative effect should be written.

### 4.3 The regime-change risk (H2) is checked by the placebo in space, not by the one in time

The January 2021 placebo had been planned (design document, "The three serious problems", point 1, and H2) precisely for
the European regime change of 2021–2023. With the reduced Phase 4 it was replaced by January 2017, which
falls in a quiet period and therefore does **not** check that risk. The remaining check is the placebo
in space (same years, countries without a currency change). The paper says so in one sentence.

### 4.4 The placebo in space on `CP111`

**Update of 9 November 2026: the group decided to use it** (see `pre_registered_choices.md`, section 11). It goes in
the appendix with the transparency statement: the rule was written before estimating it, and the result (Croatia 1st out of 15,
|impact| / pre RMSE = 10.7 against 8.4 for Luxembourg) supports the only significant result. Luxembourg (2.1 points in January
2023 without a currency change) should be cited: January jumps in restaurant prices exist even without the euro, but not of
this relative size.

## 5. Code corrections (9 November 2026)

Corrections to the points of section 3. No estimate changes: 02, 07 and 21 were rerun, and all CSV and RDS
files of 07 and 21 are identical to before.

| File | What changed |
|---|---|
| `R/config.R` | `placebo_dates` = January 2017 (the placebo actually run, `pre_registered_choices.md` section 9) instead of the two superseded placebos (January 2018 and 2021) |
| `R/phase4_robustness/21_placebo_time.R` | the fake date is read from `placebo_dates` instead of being hard-coded in four places (same result) |
| `R/phase1_data/02_check_data.R` | the placebo check verifies 144 pre-period months and 36 fake post-period months within December 2022; the checks go from 30 to 29 (`data_checks.csv`, `docs/phase1_data/data_checks.md`) |
| `R/phase2_cv/07_cv_forecasts.R` | canonical-correlation figure with the 0.71 threshold of the rule (`bai_ng_canonical_correlation.png`); run time corrected |
| READMEs of `R/phase1_data/`, `R/phase2_cv/`, `R/phase3_estimation/`, `R/phase4_robustness/` | outdated sentences and run times updated |

The `CP111` placebo in space (script 23) is used as a check of the restaurant result, not as a test:
the `CP111` impact test remains the CV one (t = 8.44, p = 1/61).
