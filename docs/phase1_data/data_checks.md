# Data checks (Phase 1)

Result of `R/phase1_data/02_check_data.R` on the data in `data/raw/` (Eurostat `prc_hicp_minr`, unit I25,
and `prc_hicp_iw`, downloaded in October 2026). Full table: `output/phase1_data/data_checks.csv`;
noise of the Croatian series: `output/phase1_data/croatian_series_noise.csv`.

**Outcome: the data are suitable for the analysis described in the design document.** All 30 checks pass
(27 original + 3 on the noise of the Croatian series, added on 21/10/2026, step 1b.3).

## Samples

| | Design document | Data |
|---|---|---|
| T0 (Jan 2005 – Dec 2022) | ≈ 216 | 216 |
| T1 (Jan 2023 – Dec 2025) | 36 | 36 |
| Start of the Croatian series | to be checked | December 1997 (groups, divisions, total) |

Series are considered complete if they have no missing months and no values ≤ 0 between January 2005 and December 2025.

## Size of the problem

| Level | N controls (EU25) | with NO/IS/CH | Croatian n0 | N/T0 |
|---|---|---|---|---|
| Total | 25 | 27 | 1 | 0.1 |
| Divisions | 325 | 351 | 13 | 1.5 |
| **Groups (main)** | **1,113** | 1,198 | **46** | **5.2** |
| Classes (robustness) | 2,711 | 2,907 | 103 | 12.6 |
| Subclasses | 1,481 | 1,481 | 0 | — |

- Groups: matches design B in Table 1 (≈ 1,000 series, N/T0 ≈ 5). Even in the initial
  CV window (120 months) N/n = 9.3: OLS on the full panel does not exist at any origin.
- Classes: about 108 per country, not ≈ 90 as estimated in the design document (Table 1 to be updated).
- Subclasses: unusable, the Croatian series start in December 2014.

## Treated units

- Croatian headline HICP (`TOTAL`, the CP00 of the design document): complete.
- 46 Croatian groups out of 50. Missing: CP013, CP022, CP103 (zero weight in Croatia) and CP082, which starts in 2011.
  The 46 groups cover 100% of Croatian expenditure in 2023 and have positive weights in 2023–2025.
- Items for the heterogeneity sub-question, all complete: CP111 (restaurants and cafés),
  CP131 (personal care), CP011 (food), CP045 (energy).

## Donor pool

- All 25 EU countries (without HR and BG) have complete groups: from 41 (DK, NL) to 48 (PL).
- Low-dimensional benchmark (design A): each Croatian item has between 14 (CP102) and 25 controls.
- Robustness: Norway 37 groups, Switzerland 48, **Iceland 0** (its HICP starts in 2015).
  The extended donor pool is therefore in practice "+ Norway and Switzerland".

## Cross-validation and placebo

- Rolling CV: 216 − 120 − 36 + 1 = 61 origins, as in the design document.
- Placebo in time (updated on 9 November 2026): a single one, **January 2017**, 144 pre months and 36 months of
  fictitious post (up to December 2019, before COVID and the actual treatment), decided on 7 November 2026
  (`docs/pre_registered_choices.md`, section 9). The first version of this check had the two placebos of the
  design document up to v2.16: January 2018 (156 pre months; with 36 months of post it included COVID) and
  January 2021 (only 24 months of post before 2023).

## Factor structure

PCA on the 1,113 control groups, monthly log changes, calendar-month means removed,
standardised, January 2005 – December 2022 (215 × 1,113):

- Variance explained by 1 / 3 / 5 / 10 factors: 7.3% / 13.1% / 17.6% / 25.4%.
- Bai and Ng IC_p2 criterion (kmax = 15): **3 factors**.

Common factors exist and Bai-Ng selects few of them, as expected. However, they explain a modest
share of the variance of the monthly changes, which are very noisy: this is a point to discuss
in the paper and one more reason for FarmTreat (which also uses the idiosyncratic part) and for the
robustness check with annual changes.

## Noise of the Croatian series (design document v2.12)

How much the factors of the controls explain the Croatian series **before the euro**. This is the first step of
Bai and Wang: if the factors explain little, the counterfactual is imprecise.

How it is computed (all on the pre-period only, January 2005 – December 2022, 216 months):

- controls: `*_raw_inflation` files in `data/processed/`, calendar-month means removed and
  (standardised version) divided by the standard deviation, both computed on the pre-period only;
- PCA on the controls; explained variance = share of the panel variance explained by the first k factors;
- pre R² = R² of the regression of the Croatian series deseasonalised with two blocks
  (`hr_deseas_2blocks`) on an intercept and the first k factors; for CP111 also the January 2017 impulse,
  as in the Bai and Wang pre-period regression.

Panels and k as in the methods of v2.12: divisions with k = 2 (Bai and Wang, Bai and Ng), groups with
k = 14 (PCR and FarmTreat, k of the v2.8 CV, to be reconfirmed in Phase 2); groups with k = 3 only for
comparison with Table 14 of the design document.

**Standardised version (main)**

| Panel | N | k | Use | Variance explained by 1 / 3 / 5 factors | Variance explained by k factors | Pre R² TOTAL | Pre R² CP111 |
|---|---|---|---|---|---|---|---|
| Divisions | 325 | 2 | Bai and Wang, Bai and Ng | 9.7 / 18.3 / 23.4% | 14.8% | **0.53** | **0.56** |
| Groups | 1,113 | 14 | PCR, FarmTreat | 7.3 / 13.1 / 17.6% | 30.4% | **0.56** | **0.59** |
| Groups | 1,113 | 3 | comparison Tab. 14 | 7.3 / 13.1 / 17.6% | 13.1% | 0.43 | 0.54 |

**Non-standardised version (comparison)**

| Panel | N | k | Variance explained by 1 / 3 / 5 factors | Variance explained by k factors | Pre R² TOTAL | Pre R² CP111 |
|---|---|---|---|---|---|---|
| Divisions | 325 | 2 | 14.7 / 31.3 / 41.6% | 23.5% | **0.00** | 0.10 |
| Groups | 1,113 | 14 | 7.1 / 17.2 / 24.8% | 46.2% | 0.42 | 0.34 |
| Groups | 1,113 | 3 | 7.1 / 17.2 / 24.8% | 17.2% | 0.00 | 0.08 |

How to read it:

- **Standardised: the factors explain about half of the monthly changes of TOTAL and CP111**
  (R² 0.53–0.59). The monthly changes of the single control items are instead very noisy:
  the factors explain only 13–30% of the panel variance. This is the picture described in the
  design document: the factors are estimated well anyway, the limit is the precision on the Croatian series.
- **Comparison with Table 14 of the design document** (groups, k = 3): the explained variance is identical
  (7.3 / 13.1 / 17.6%). The R² are a bit higher (TOTAL 0.43 against 0.40; CP111 0.54 against 0.45)
  because of the v2.11 choices: two Croatian seasonal blocks and, for CP111, the January 2017 impulse
  (without the impulse the R² of CP111 is 0.44, as in the design document).
- **Non-standardised: with few factors the R² of TOTAL collapses to about zero** (0.003 with the
  divisions and k = 2). Without standardisation the first factors follow the most volatile series (which
  weigh more in the variance) and not the common movement that matters for the Croatian headline index;
  many factors (k = 14) are needed to recover an R² of 0.42. This is an argument in favour of
  standardisation as the main version, to be confirmed with the CV (Phase 2).
- The R² is not the decisive measure: for the effect of the euro what matters is the error of the counterfactual on the
  price level, which is measured with the cross-validation.

In the paper: explained variance of the panel, pre R² of TOTAL and CP111 and,
after Phase 2, the table of the minimum detectable effect.

## To keep in mind in the cleaning

- Values ≤ 0: in the groups only in Bulgaria (excluded); 2 values in Estonian classes, to be excluded
  before taking logs (already excluded in the counts above).
- Some very large monthly jumps (e.g. DE CP082 December 2014, HU CP063 April 2008,
  SK CP091 December 2005): probably regulatory or methodological changes, to be checked.
