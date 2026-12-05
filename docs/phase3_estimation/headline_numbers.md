# Phase 3, step 3.5: the three headline numbers

Script: `R/phase3_estimation/19_headline_numbers.R`. Output: `output/phase3_estimation/headline_numbers_summary.csv`,
`headline_numbers_cumulative.csv`, `checks_19_headline_numbers.txt` (format in the README of `R/phase3_estimation/`).
Choices followed: `docs/pre_registered_choices.md`, sections 1, 2, 4, 5, 7 and 8; design document, sections "Croatian outcomes"
and "From the effect on inflation to the effect on the level"; outline, step 3.5. No choice changed.

**Status.** Script run on 7 November 2026 (R 4.4.3, glmnet 5.0): all checks passed, numbers
equal to those of the independent check done earlier on the same CSVs. The `CP111` path (check 7)
matches the impact of script 18 (difference 3·10⁻⁷).

## What is done

Std version, percentage points on the price level. No new estimates for `TOTAL`: the numbers
come from the outputs of steps 3.1–3.4 and from the CV errors at h = 1 (`output/phase2_cv/cv_errors.csv`,
script 08).

- **Impact in January 2023** (`TOTAL` and `CP111`): FarmTreat effect (k = 14) from step 3.2;
  t = effect / h = 1 RMSE of the method's CV; empirical p = (1 + #{|e| ≥ |effect|}) / (n + 1).
  Robustness: OLS benchmark (3.4) and Bai and Wang pre (3.1), each with its own CV errors. For
  `TOTAL`, Bai and Ng (re-estimated and tall-wide, 3.3) only as a comparison: the effect, without t or p.
- **Cumulative at December 2023 and 2025** (`TOTAL`, FarmTreat): sum of the monthly effects, with the 95% band
  and the p from the 181 blocks of 36 months of pre-period residuals, already computed by `18_farmtreat.R`.
- **Average effect over the 36 months** of Bai and Wang and Bai and Ng, with the interval produced by 3.1 and 3.3. They are not
  used for the cumulative effect.
- **`CP111`, cumulative** (appendix, descriptive only): `18_farmtreat.R` saves only the impact, so
  script 19 recomputes the FarmTreat path with the same function and the same data as script 18,
  taken from its code and not rewritten. It then checks that January 2023 matches the impact already saved.
  No bands, no p.

Step 3.2 (`18_farmtreat.R`) is the one merged into `main` with PRs #33 and #34. Section 8 of
`pre_registered_choices.md` (block inference, p-value only for the cumulative effect) is the one used by the cumulative effects; approved by the
group on 7 November 2026.

## Checks

| # | Check | Outcome (independent verification) |
|---|---|---|
| 1 | CV errors at h = 1: 61 for `TOTAL`; for `CP111` 61 − 1 = 60 (only the December 2016 origin excluded, with h = 1 in January 2017), for all three methods | OK: the denominators are 62 and 61, as in the design document |
| 2 | RMSE recomputed from the errors = `cv_rmse.csv` | OK, equal to the sixth digit |
| 3 | Thresholds 1.96 × RMSE = design document, within 0.006 | OK: 0.468 / 0.515 / **0.455** (`TOTAL`); 0.654 / 0.718 / 0.658 (`CP111`) |
| 4 | t and p at the impact = those already saved by 18 (FarmTreat) and 14 (Bai and Wang) | OK |
| 5 | FarmTreat cumulative = sum of the monthly effects (max difference 3·10⁻⁶, rounding); December 2023 and 2025 = `farmtreat_summary.csv` | OK |
| 6 | ρ₂ (`TOTAL` std) from `rho_diagnostics.csv` | 0.9981 ≥ 0.71: Bai and Ng as a comparison |
| 7 | `CP111`: January 2023 of the recomputed path = impact of script 18 | OK (difference 3·10⁻⁷) |

Note on the Bai and Wang threshold for `TOTAL`: 1.96 × 0.2321 = 0.4550, which the design document rounds to 0.46.

## Main numbers

**`TOTAL`, impact in January 2023**

| Method | Role | Effect | RMSE h = 1 | Threshold | t | Empirical p | Significant (t / p) |
|---|---|---|---|---|---|---|---|
| FarmTreat, k = 14 | main | 0.413 | 0.239 | 0.468 | 1.73 | 0.113 (7/62) | no / no |
| OLS benchmark | robustness | −0.218 | 0.263 | 0.515 | −0.83 | 0.452 (28/62) | no / no |
| Bai and Wang pre | robustness | −0.409 | 0.232 | 0.455 | −1.76 | 0.113 (7/62) | no / no |
| Bai and Ng, re-estimated | comparison | −0.416 | — | — | — | — | — |
| Bai and Ng, tall-wide | comparison | −0.403 | — | — | — | — | — |

**`TOTAL`, FarmTreat cumulative** (95% band and p from the 181 blocks)

| Outcome | Effect | 95% band | Block p |
|---|---|---|---|
| December 2023 | 2.170 | [0.101; 3.843] | 0.027 (5/182) |
| December 2025 | 7.948 | [5.715; 9.376] | 0.005 (1/182, the minimum) |

Under section 8 of `pre_registered_choices.md`, a p at the minimum is written "larger than any 36-month period of the
pre-period", not "p = 0.005".

**`TOTAL`, average effect over the 36 months** (points per month; from steps 3.1 and 3.3)

| Method | Average effect | 95% CI | p |
|---|---|---|---|
| Bai and Wang pre | 0.113 | [−0.009; 0.236] | 0.070 |
| Bai and Ng, re-estimated | 0.113 | [0.021; 0.205] | 0.016 |
| Bai and Ng, tall-wide (comparison) | 0.115 | [0.020; 0.209] | 0.017 |

**`CP111`, impact in January 2023**

| Method | Role | Effect | RMSE h = 1 | Threshold | t | Empirical p | Significant (t / p) |
|---|---|---|---|---|---|---|---|
| FarmTreat, k = 14 | main | 2.819 | 0.334 | 0.654 | 8.44 | 0.016 (1/61, the minimum) | yes / yes |
| OLS benchmark | robustness | 2.436 | 0.367 | 0.718 | 6.65 | 0.016 (1/61) | yes / yes |
| Bai and Wang pre | robustness | 1.901 | 0.336 | 0.658 | 5.66 | 0.016 (1/61) | yes / yes |

A p at the minimum means that the effect is larger than all 60 CV errors of the method (the largest is
1.56 with FarmTreat, 1.36 with OLS, 1.57 with Bai and Wang).

`CP111` cumulative (appendix, descriptive only, `headline_numbers_cumulative.csv`): 6.94 points at December 2023,
17.19 at December 2025.

The reading of the results in the paper follows the outline, step 5.4, and sections 4 and 5 of `pre_registered_choices.md`.
